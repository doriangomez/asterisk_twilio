# Troncal SIP: Twilio Elastic SIP Trunking + Asterisk PJSIP

## Guía completa de configuración — Producción

---

## Tabla de Contenidos

1. [Arquitectura](#1-arquitectura)
2. [Pre-requisitos](#2-pre-requisitos)
3. [Configuración en Twilio Console](#3-configuración-en-twilio-console)
4. [Configuración en Asterisk](#4-configuración-en-asterisk)
5. [Firewall](#5-firewall)
6. [Pruebas de Validación](#6-pruebas-de-validación)
7. [Troubleshooting](#7-troubleshooting)
8. [Rollback Plan](#8-rollback-plan)
9. [Checklist de Producción](#9-checklist-de-producción)
10. [Anexos](#10-anexos)

---

## 1. Arquitectura

```
┌─────────────────────────────────────────────────────────────────────┐
│                        FLUJO SALIENTE                              │
│                                                                     │
│  [Softphone]  ──SIP──▶  [Asterisk]  ──SIP──▶  [Twilio]  ──▶  PSTN │
│   ext 1001            pjsip.conf           Termination              │
│                       extensions.conf      IP ACL auth              │
│                                            .pstn.twilio.com         │
└─────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────┐
│                        FLUJO ENTRANTE                              │
│                                                                     │
│  PSTN  ──▶  [Twilio]  ──SIP──▶  [Asterisk]  ──SIP──▶  [Softphone] │
│           Origination          from-twilio            ext 1001      │
│           SIP URI              identify/match                       │
│           DID asociado         por IPs Twilio                       │
└─────────────────────────────────────────────────────────────────────┘
```

### Componentes

| Componente | Rol | Protocolo |
|---|---|---|
| Asterisk | PBX, ruteo de llamadas | PJSIP (SIP + RTP sobre UDP) |
| Twilio Elastic SIP Trunk | Gateway PSTN | SIP over UDP/TCP/TLS |
| Termination | Salida Asterisk → Twilio → PSTN | IP ACL auth |
| Origination | Entrada PSTN → Twilio → Asterisk | identify/match IPs |
| Codecs | G.711 μ-law (PCMU) y A-law (PCMA) | Únicos soportados por Twilio |

### Decisiones de Diseño

- **Sin registro SIP**: Trunking puro, no softphone. Asterisk no se "registra" con Twilio.
- **IP ACL para salida**: Twilio valida que los INVITEs salientes vengan de tu IP pública.
- **identify/match para entrada**: Asterisk valida que los INVITEs entrantes vengan de IPs oficiales de Twilio.
- **UDP primero**: Arrancamos sin TLS/SRTP para simplificar diagnóstico.
- **direct_media=no**: Todo el RTP pasa por Asterisk (necesario para NAT y grabación).

---

## 2. Pre-requisitos

### En el servidor

| Requisito | Descripción |
|---|---|
| Asterisk | Versión 16+ con PJSIP compilado (18+ recomendado) |
| OS | Debian 11+, Ubuntu 20.04+, CentOS 8+, Rocky 8+ |
| IP pública | Fija o elástica, accesible desde Internet |
| DNS | Capaz de resolver `*.pstn.twilio.com` |
| Firewall | Puertos SIP y RTP abiertos (ver sección 5) |
| Acceso root | Para editar configuración y firewall |

### En Twilio

| Requisito | Descripción |
|---|---|
| Cuenta Twilio | Activa, con crédito o plan |
| Elastic SIP Trunking | Habilitado en la cuenta |
| Número DID | Al menos un número comprado |
| Termination URI | Se crea en el paso 3 |
| IP ACL | Tu IP pública agregada |

### Herramientas recomendadas

```bash
# Debian/Ubuntu
sudo apt install -y sngrep tcpdump dnsutils sipsak ngrep

# CentOS/Rocky
sudo yum install -y sngrep tcpdump bind-utils ngrep
```

### Verificación de prerrequisitos

```bash
# Ejecutar el script de pre-flight
sudo bash scripts/pre-flight-check.sh
```

---

## 3. Configuración en Twilio Console

### 3A. Crear el Elastic SIP Trunk

1. Ir a **Twilio Console** → **Elastic SIP Trunking** → **Trunks**
2. Click **Create new SIP Trunk**
3. Nombre: `asterisk-produccion` (o nombre descriptivo)
4. Click **Create**
5. **Anotar el Trunk SID**: `TKxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx`

> **Tipo de trunk**: Para este montaje inicial usamos trunk normal (sin TLS/SRTP).
> Para Secure Trunking, ver Anexo A.

### 3B. Configurar Termination (llamadas salientes)

La Termination es el punto de entrada de tus llamadas salientes. Asterisk envía INVITEs a esta URI y Twilio los entrega a la PSTN.

1. En el trunk creado, ir a pestaña **Termination**
2. **Termination SIP URI**: elegir un nombre único, por ejemplo:
   ```
   mi-empresa.pstn.twilio.com
   ```
   > Este dominio es el que Asterisk usará en el `from_domain` y `contact` de pjsip.conf
   > y como destino en `Dial(PJSIP/numero@twilio-trunk)` del dialplan.

3. **Authentication** → **IP Access Control Lists**:
   - Click **+** para crear nueva ACL
   - Nombre: `asterisk-server`
   - Agregar tu IP pública: `TU_IP_PUBLICA/32`
   - Guardar

4. **Credential Lists** (opcional, no usada en esta implementación):
   - Se puede configurar como respaldo, ver Anexo B

5. Click **Save**

**Lo que pasa técnicamente**: Cuando Asterisk envía un INVITE a `sip:+573001234567@mi-empresa.pstn.twilio.com`, Twilio verifica que la IP de origen está en la ACL. Si coincide, acepta y rutea la llamada a la PSTN.

### 3C. Configurar Origination (llamadas entrantes)

La Origination le dice a Twilio a dónde enviar las llamadas entrantes (las que llegan a tus DIDs).

1. En el trunk, ir a pestaña **Origination**
2. Click **Add new Origination URI**
3. Configurar:

   | Campo | Valor | Descripción |
   |---|---|---|
   | Origination SIP URI | `sip:entrada@TU_IP_PUBLICA:5060` | Twilio envía INVITEs aquí |
   | Priority | 10 | Prioridad (menor = preferido) |
   | Weight | 10 | Peso para balanceo |
   | Enabled | ✓ | Activo |

   > **Opciones de user-part**:
   > - `sip:entrada@TU_IP:5060` → Twilio envía siempre `entrada` como user-part. Útil si quieres rutear todo al mismo lugar.
   > - `sip:TU_IP:5060` → Twilio envía el DID llamado como user-part (ej: `+573001234567`). Útil si tienes múltiples DIDs.
   >
   > Para este montaje usamos `entrada` como user-part fijo, que en el dialplan va al contexto `from-twilio` extensión `entrada`.

4. Si quieres **failover**, agrega una segunda Origination URI con Priority mayor:

   | Campo | Valor |
   |---|---|
   | Origination SIP URI | `sip:entrada@IP_BACKUP:5060` |
   | Priority | 20 |
   | Weight | 10 |

5. Click **Save**

### 3D. Asociar Números DID

1. Ir a **Twilio Console** → **Phone Numbers** → **Manage** → **Active Numbers**
2. Seleccionar el número DID (ej: `+573001234567`)
3. En la sección **Voice Configuration**:
   - **Configure with**: `SIP Trunk`
   - **SIP Trunk**: seleccionar `asterisk-produccion`
4. Click **Save**

> **Importante**: Solo los números asociados al trunk enviarán llamadas a tu Origination URI.
> Si compras nuevos números, debes asociarlos al trunk.

### 3E. Resumen de configuración Twilio

| Parámetro | Valor |
|---|---|
| Trunk Name | `asterisk-produccion` |
| Trunk SID | `TKxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx` |
| Termination URI | `mi-empresa.pstn.twilio.com` |
| Auth Type | IP ACL |
| IP en ACL | `TU_IP_PUBLICA/32` |
| Origination URI | `sip:entrada@TU_IP_PUBLICA:5060` |
| DID asociado | `+573001234567` |
| Secure Trunk | No (primera versión) |

---

## 4. Configuración en Asterisk

### 4A. Backup de archivos existentes

```bash
# SIEMPRE hacer backup antes de modificar
BACKUP_DIR="/etc/asterisk/backup-$(date +%Y%m%d-%H%M%S)"
sudo mkdir -p "$BACKUP_DIR"
sudo cp /etc/asterisk/pjsip.conf "$BACKUP_DIR/" 2>/dev/null
sudo cp /etc/asterisk/extensions.conf "$BACKUP_DIR/" 2>/dev/null
sudo cp /etc/asterisk/rtp.conf "$BACKUP_DIR/" 2>/dev/null
echo "Backup creado en: $BACKUP_DIR"
```

### 4B. Desactivar chan_sip (si está activo)

```bash
# Verificar si chan_sip está cargado
sudo asterisk -rx "module show like chan_sip"

# Si aparece chan_sip.so, desactivarlo en modules.conf
echo "noload = chan_sip.so" | sudo tee -a /etc/asterisk/modules.conf

# Recargar
sudo asterisk -rx "core reload"
```

### 4C. Copiar archivos de configuración

```bash
# Copiar los archivos generados a /etc/asterisk/
sudo cp asterisk-conf/pjsip.conf /etc/asterisk/pjsip.conf
sudo cp asterisk-conf/extensions.conf /etc/asterisk/extensions.conf
sudo cp asterisk-conf/rtp.conf /etc/asterisk/rtp.conf

# Ajustar permisos
sudo chown asterisk:asterisk /etc/asterisk/pjsip.conf
sudo chown asterisk:asterisk /etc/asterisk/extensions.conf
sudo chown asterisk:asterisk /etc/asterisk/rtp.conf
sudo chmod 640 /etc/asterisk/pjsip.conf
sudo chmod 640 /etc/asterisk/extensions.conf
sudo chmod 640 /etc/asterisk/rtp.conf
```

### 4D. Personalizar pjsip.conf

Edita `/etc/asterisk/pjsip.conf` y reemplaza los valores marcados:

| Placeholder | Reemplazar con | Ejemplo |
|---|---|---|
| `TU_IP_PUBLICA` | Tu IP pública real | `203.0.113.50` |
| `TU_TRUNK_TERMINATION_DOMAIN` | Dominio de terminación Twilio | `mi-empresa` |
| Contraseñas de extensiones | Contraseñas seguras | `S3gur@P4ss2024!` |
| `from_user` | Número Twilio E.164 (descomentar) | `+573001234567` |

**Si estás detrás de NAT**, descomenta las líneas en la sección transport:

```ini
[transport-udp]
type = transport
protocol = udp
bind = 0.0.0.0:5060
external_signaling_address = 203.0.113.50
external_media_address = 203.0.113.50
local_net = 10.0.0.0/8
local_net = 172.16.0.0/12
local_net = 192.168.0.0/16
```

**Si tienes IP pública directa** (sin NAT), deja las líneas `external_*` comentadas.

### 4E. Personalizar extensions.conf

Edita `/etc/asterisk/extensions.conf` y ajusta las variables globales:

```ini
[globals]
TWILIO_TERM_DOMAIN = mi-empresa.pstn.twilio.com
COUNTRY_CODE = 57
OUTBOUND_CALLERID = +573001234567
DEFAULT_EXTENSION = 1001
RING_TIMEOUT = 30
```

### 4F. Recargar Asterisk

```bash
# Opción 1: Recarga completa (sin reiniciar)
sudo asterisk -rx "core reload"

# Opción 2: Recarga solo PJSIP
sudo asterisk -rx "module reload res_pjsip.so"

# Opción 3: Reinicio completo (si hay problemas)
sudo systemctl restart asterisk
```

### 4G. Explicación de cada archivo

#### pjsip.conf — Objetos y parámetros clave

| Objeto | Tipo | Propósito |
|---|---|---|
| `[transport-udp]` | transport | Cómo escucha/envía SIP Asterisk |
| `[twilio-trunk]` endpoint | endpoint | Define la troncal Twilio (codecs, NAT, contexto) |
| `[twilio-trunk]` aor | aor | Dirección de contacto para llamadas salientes |
| `[twilio-trunk-identify]` | identify | Reconoce INVITEs entrantes de Twilio por IP |
| `[1001]` endpoint | endpoint | Extensión interna de prueba |
| `[1001-auth]` | auth | Credenciales de la extensión |
| `[1001-aor]` | aor | Registro de contacto de la extensión |

**Parámetros críticos del endpoint twilio-trunk:**

| Parámetro | Valor | Por qué |
|---|---|---|
| `context = from-twilio` | Contexto dialplan | Las llamadas entrantes de Twilio caen aquí |
| `disallow = all` / `allow = ulaw,alaw` | Codecs | Twilio solo soporta PCMU/PCMA |
| `direct_media = no` | Desactivado | RTP siempre pasa por Asterisk (necesario con NAT) |
| `force_rport = yes` | Activado | Responder al puerto de origen real |
| `rewrite_contact = yes` | Activado | Reescribir Contact con IP real |
| `rtp_symmetric = yes` | Activado | Enviar RTP al mismo puerto que recibe |
| `from_domain` | Termination URI | Twilio valida este dominio |
| `dtmf_mode = rfc4733` | RFC 4733 | DTMF out-of-band, estándar con Twilio |

#### extensions.conf — Contextos

| Contexto | Propósito |
|---|---|
| `[internal]` | Extensiones internas, marcado entre extensiones, salida a PSTN |
| `[outbound-twilio]` | Normalización E.164 y envío de la llamada al trunk Twilio |
| `[from-twilio]` | Recepción de llamadas entrantes desde Twilio |

#### rtp.conf — Rango RTP

| Parámetro | Valor | Por qué |
|---|---|---|
| `rtpstart = 10000` | Puerto inicial | Primer puerto RTP disponible |
| `rtpend = 20000` | Puerto final | ~5000 llamadas simultáneas posibles |

### 4H. pjsip_wizard.conf — Pros y contras

| Aspecto | pjsip.conf tradicional | pjsip_wizard.conf |
|---|---|---|
| Legibilidad | Cada objeto es explícito | Compacto, todo en un bloque |
| Control | Total, parámetro por parámetro | Abstraído, menos granular |
| Mantenimiento | Fácil de entender por cualquier admin | Requiere conocer la sintaxis wizard |
| Documentación | Amplia, estándar en la comunidad | Menos documentado |
| Recomendación | **Usar para producción** | Útil para prototipos rápidos |

**Decisión**: Usamos `pjsip.conf` tradicional porque es más explícito, mejor documentado y más fácil de depurar en producción.

---

## 5. Firewall

### 5A. Puertos requeridos

| Protocolo | Puerto(s) | Dirección | Fuente | Propósito |
|---|---|---|---|---|
| UDP | 5060 | Entrante | Twilio Signaling IPs | SIP señalización (INVITEs entrantes) |
| UDP | 5060 | Saliente | Tu servidor → Twilio | SIP señalización (INVITEs salientes) |
| UDP | 10000-20000 | Entrante | 168.86.128.0/18 | RTP media (audio) |
| UDP | 10000-20000 | Saliente | Tu servidor → Twilio | RTP media (audio) |

### 5B. IPs oficiales de Twilio

#### Señalización SIP (puertos 5060, 5061)

| Región | CIDR | IPs |
|---|---|---|
| N. America — Virginia | `54.172.60.0/30` | 54.172.60.0 – 54.172.60.3 |
| N. America — Oregon | `54.244.51.0/30` | 54.244.51.0 – 54.244.51.3 |
| Europe — Ireland | `54.171.127.192/30` | 54.171.127.192 – 54.171.127.195 |
| Europe — Frankfurt | `35.156.191.128/30` | 35.156.191.128 – 35.156.191.131 |
| Asia Pacific — Tokyo | `54.65.63.192/30` | 54.65.63.192 – 54.65.63.195 |
| Asia Pacific — Singapore | `54.169.127.128/30` | 54.169.127.128 – 54.169.127.131 |
| Asia Pacific — Sydney | `54.252.254.64/30` | 54.252.254.64 – 54.252.254.67 |
| South America — São Paulo | `177.71.206.192/30` | 177.71.206.192 – 177.71.206.195 |

#### Media RTP (puertos 10000-60000)

| Alcance | CIDR |
|---|---|
| Global (todas las regiones) | `168.86.128.0/18` |

> **Fuente**: https://www.twilio.com/docs/sip-trunking/ip-addresses
> Verificar periódicamente por si Twilio agrega nuevas IPs.

### 5C. Aplicar reglas de firewall

```bash
# Usar el script incluido
sudo bash scripts/firewall-setup.sh ufw       # Para UFW
sudo bash scripts/firewall-setup.sh iptables   # Para iptables
sudo bash scripts/firewall-setup.sh firewalld  # Para firewalld
```

### 5D. Cloud providers — Security Groups

Si tu servidor está en un cloud provider, además del firewall del OS debes abrir puertos en el security group o firewall del proveedor:

**AWS (Security Groups)**:
```
Inbound Rules:
  UDP 5060    from 54.172.60.0/30, 54.244.51.0/30, ... (todas las IPs Twilio)
  UDP 10000-20000 from 168.86.128.0/18
```

**GCP (Firewall Rules)**:
```
gcloud compute firewall-rules create allow-twilio-sip \
  --allow udp:5060 \
  --source-ranges "54.172.60.0/30,54.244.51.0/30,54.171.127.192/30,35.156.191.128/30,54.65.63.192/30,54.169.127.128/30,54.252.254.64/30,177.71.206.192/30"

gcloud compute firewall-rules create allow-twilio-rtp \
  --allow udp:10000-20000 \
  --source-ranges "168.86.128.0/18"
```

**DigitalOcean / Vultr / Linode**: Configurar en el panel de Cloud Firewall equivalente.

---

## 6. Pruebas de Validación

### 6A. Pruebas en Asterisk CLI

Conectar al CLI de Asterisk:

```bash
sudo asterisk -rvvvvv
```

**Verificar transporte:**
```
asterisk*CLI> pjsip show transports
```
Debe mostrar `transport-udp` con estado `UDP` en puerto `5060`.

**Verificar endpoints:**
```
asterisk*CLI> pjsip show endpoints
```
Debe mostrar `twilio-trunk` y `1001`.

**Verificar AORs:**
```
asterisk*CLI> pjsip show aors
```
Debe mostrar `twilio-trunk` con contacto `sip:mi-empresa.pstn.twilio.com`.

**Verificar identify:**
```
asterisk*CLI> pjsip show identifies
```
Debe mostrar `twilio-trunk-identify` con todas las IPs de Twilio.

**Activar logging detallado:**
```
asterisk*CLI> pjsip set logger on
asterisk*CLI> core set verbose 5
asterisk*CLI> core set debug 5
```

### 6B. Pruebas funcionales

#### Llamada saliente: Extensión → PSTN

1. Registrar softphone (Zoiper, Linphone, MicroSIP) con:
   - Server: IP de Asterisk
   - User: `1001`
   - Password: la configurada en pjsip.conf
   - Transport: UDP

2. Marcar: `9573001234567` (prefijo 9 + código país + número)

3. Verificar en CLI:
   ```
   -- Executing [9573001234567@internal:1] NoOp("PJSIP/1001-00000001", "Salida PSTN con prefijo 9: 9573001234567")
   -- Executing [+573001234567@outbound-twilio:1] NoOp(...)
   -- Called PJSIP/+573001234567@twilio-trunk
   -- PJSIP/twilio-trunk-00000002 answered
   ```

4. Verificar:
   - Audio bidireccional ✓
   - Caller ID en el teléfono destino = tu número Twilio ✓
   - Codec negociado: PCMU o PCMA ✓

#### Llamada entrante: PSTN → Extensión

1. Llamar al DID Twilio desde un celular

2. Verificar en CLI:
   ```
   -- Executing [entrada@from-twilio:1] NoOp("PJSIP/twilio-trunk-00000003", "=== ENTRANTE TWILIO user-part fijo ===")
   -- Executing [...] Dial(PJSIP/1001,30,tTrR)
   -- Called PJSIP/1001
   -- PJSIP/1001-00000004 answered
   ```

3. Verificar:
   - El softphone suena ✓
   - Audio bidireccional ✓
   - Caller ID del celular aparece ✓

#### Echo Test (audio bidireccional)

```
Marcar *60 desde el softphone
```
Debes escucharte a ti mismo. Si no te escuchas, hay problema de NAT/RTP.

### 6C. Pruebas de red

**Verificar puertos abiertos:**
```bash
ss -ulnp | grep -E "5060|10000"
```

**Verificar resolución DNS:**
```bash
dig mi-empresa.pstn.twilio.com
dig +short mi-empresa.pstn.twilio.com
```

**Probar conectividad SIP a Twilio:**
```bash
# Con sipsak
sipsak -vv -s sip:test@mi-empresa.pstn.twilio.com

# Con ncat
nc -z -v -u 54.172.60.0 5060
```

**Capturar tráfico SIP (diagnóstico):**
```bash
# Con sngrep (interfaz visual)
sudo sngrep -d eth0 port 5060

# Con tcpdump (raw)
sudo tcpdump -i eth0 -n -s 0 port 5060 -w /tmp/sip-capture.pcap
```

**Verificar NAT/Contact:**
```bash
# En Asterisk CLI, con pjsip logger activado, buscar el Contact header
# en los INVITEs salientes. Debe tener la IP PÚBLICA, no la privada.
# Si ves Contact: <sip:xxx@10.0.0.5:5060>, hay problema de NAT.
```

### 6D. Verificación de codec

```
asterisk*CLI> core show channel PJSIP/twilio-trunk-00000001
```
Buscar la línea `NativeFormats` — debe decir `ulaw` o `alaw`.

### 6E. Verificación de DTMF

1. Llamar desde el softphone a un servicio IVR conocido
2. Presionar dígitos
3. Verificar que los tonos son reconocidos por el IVR remoto
4. En el CLI, verificar que los eventos DTMF aparecen como RFC 4733

---

## 7. Troubleshooting

### 7A. Tabla de errores comunes

| # | Síntoma | Causa probable | Dónde mirar | Cómo corregir |
|---|---|---|---|---|
| 1 | `Could not create dialog to invalid URI` | El Request-URI no tiene dominio válido o el AOR no tiene contact | Asterisk CLI + pjsip.conf | Verificar que el AOR `twilio-trunk` tiene `contact = sip:DOMINIO.pstn.twilio.com` y que el dialplan usa `Dial(PJSIP/numero@twilio-trunk)` |
| 2 | `401 Unauthorized` | Twilio no reconoce la IP de origen | Twilio Console > Trunk > Termination > IP ACL | Agregar tu IP pública actual a la ACL. Verificar que la IP no haya cambiado. |
| 3 | `407 Proxy Authentication Required` | Twilio requiere credenciales y no se enviaron | Twilio Console + pjsip.conf | Si usas IP ACL, verificar que la IP es correcta. Si usas Credential List, agregar objeto `auth` al endpoint. |
| 4 | `408 Request Timeout` | Twilio no puede alcanzar tu servidor (entrante) o tu servidor no alcanza Twilio (saliente) | Firewall, DNS, red | Verificar firewall, puerto 5060 abierto, DNS resuelve, ruta de red funciona. |
| 5 | `504 Server Timeout` | Twilio envió INVITE pero Asterisk no respondió a tiempo | Firewall, Asterisk corriendo, puerto correcto | Verificar que Asterisk escucha en 5060, que el firewall permite tráfico de IPs Twilio, que el contexto `from-twilio` existe. |
| 6 | `415 Unsupported Media Type` | Se ofrecen codecs que Twilio no soporta | pjsip.conf, endpoint twilio-trunk | Verificar `disallow = all` + `allow = ulaw` + `allow = alaw`. Eliminar cualquier otro codec. |
| 7 | Llamada entra pero **sin audio** | NAT mal configurado, Contact con IP privada, firewall bloquea RTP | sngrep/tcpdump, pjsip.conf | Configurar `external_signaling_address`, `external_media_address`, `rtp_symmetric=yes`, `rewrite_contact=yes`. Abrir puertos RTP 10000-20000. |
| 8 | Llamada dura **30 segundos y se cae** | El ACK no llega o el Contact tiene IP privada | sngrep (buscar ACK), pjsip.conf NAT | Mismo fix que #7. El BYE llega a la IP privada del Contact y nunca alcanza Asterisk. Twilio corta por timeout. |
| 9 | Llamada **ni llega** a Asterisk | Origination URI mal configurada, DID no asociado al trunk, firewall | Twilio Console, Twilio Debugger, firewall | Verificar Origination URI (IP, puerto), DID asociado al trunk, firewall permite IPs Twilio en 5060. |
| 10 | Asterisk recibe INVITE pero **no lo asocia al endpoint** | `identify` no tiene las IPs de Twilio o match incorrecto | Asterisk CLI con `pjsip set logger on` | Verificar `[twilio-trunk-identify]` tiene todas las IPs Twilio. Buscar en CLI "Unable to find endpoint" o "No matching endpoint". |
| 11 | Caller ID sale como `Anonymous` | `from_user` no configurado o número no autorizado en Twilio | pjsip.conf, extensions.conf, Twilio Console | Configurar `from_user` en endpoint y/o `Set(CALLERID(num)=...)` en dialplan. Verificar que el número está verificado en Twilio. |
| 12 | DTMF no funciona | Modo DTMF incompatible | pjsip.conf endpoint | Configurar `dtmf_mode = rfc4733` en el endpoint. |

### 7B. Comandos de diagnóstico

```bash
# === En Asterisk CLI ===

# Ver logs SIP en tiempo real
pjsip set logger on

# Verbose máximo
core set verbose 5
core set debug 5

# Ver canales activos
core show channels

# Ver detalle de un canal
core show channel PJSIP/twilio-trunk-00000001

# Recargar sin reiniciar
module reload res_pjsip.so
dialplan reload

# Ver dialplan cargado
dialplan show from-twilio
dialplan show outbound-twilio

# === En Linux ===

# Capturar SIP con sngrep
sudo sngrep -d eth0 port 5060

# Capturar todo el tráfico SIP+RTP
sudo tcpdump -i eth0 -n -s 0 '(port 5060 or portrange 10000-20000)' -w /tmp/capture.pcap

# Verificar puertos
sudo ss -ulnp | grep -E "5060|asterisk"

# Verificar procesos Asterisk
ps aux | grep asterisk

# Logs de Asterisk
tail -f /var/log/asterisk/messages
tail -f /var/log/asterisk/full
```

### 7C. Twilio Debugger

1. Ir a **Twilio Console** → **Monitor** → **Logs** → **Errors**
2. Filtrar por SIP Trunking
3. Los errores más comunes:
   - **32009**: Could not find valid SIP authentication credentials
   - **32010**: Origination attempt failed (tu servidor no respondió)
   - **32007**: Media errors (problemas de RTP/codec)

### 7D. Diagrama de diagnóstico rápido

```
¿La llamada saliente sale de Asterisk?
├── NO → Verificar dialplan, endpoint, AOR, DNS
└── SÍ → ¿Twilio responde?
    ├── 401/407 → Verificar IP ACL en Twilio
    ├── 408/504 → Verificar red/firewall
    ├── 415 → Verificar codecs
    └── 200 OK → ¿Hay audio?
        ├── NO → Verificar NAT, RTP ports, external_media_address
        └── SÍ → ✓ Funciona

¿La llamada entrante llega a Asterisk?
├── NO → Verificar Origination URI, DID asociado, firewall
└── SÍ → ¿Asterisk la asocia al endpoint?
    ├── NO → Verificar identify/match IPs
    └── SÍ → ¿Suena la extensión?
        ├── NO → Verificar dialplan from-twilio, extensión registrada
        └── SÍ → ¿Hay audio?
            ├── NO → Verificar NAT, RTP
            └── SÍ → ✓ Funciona
```

---

## 8. Rollback Plan

Si algo sale mal, revertir es sencillo:

```bash
# 1. Identificar el backup más reciente
ls -la /etc/asterisk/backup-*/

# 2. Restaurar archivos
BACKUP_DIR="/etc/asterisk/backup-YYYYMMDD-HHMMSS"  # Ajustar fecha
sudo cp "$BACKUP_DIR/pjsip.conf" /etc/asterisk/pjsip.conf
sudo cp "$BACKUP_DIR/extensions.conf" /etc/asterisk/extensions.conf
sudo cp "$BACKUP_DIR/rtp.conf" /etc/asterisk/rtp.conf

# 3. Ajustar permisos
sudo chown asterisk:asterisk /etc/asterisk/pjsip.conf
sudo chown asterisk:asterisk /etc/asterisk/extensions.conf
sudo chown asterisk:asterisk /etc/asterisk/rtp.conf

# 4. Recargar
sudo asterisk -rx "core reload"

# 5. Verificar que todo volvió a la normalidad
sudo asterisk -rx "pjsip show endpoints"
```

### Rollback de firewall

```bash
# UFW: remover reglas Twilio
sudo ufw status numbered
sudo ufw delete NUMERO_REGLA  # Repetir para cada regla Twilio

# iptables: flush (CUIDADO: elimina TODAS las reglas)
# Mejor: borrar regla por regla
sudo iptables -D INPUT -p udp -s 54.172.60.0/30 --dport 5060 -j ACCEPT
# ... repetir para cada regla
```

---

## 9. Checklist de Producción

### Antes de activar

- [ ] Backup de configuración anterior creado
- [ ] `pre-flight-check.sh` ejecutado sin errores críticos
- [ ] IP pública del servidor anotada y verificada
- [ ] Determinar si servidor está detrás de NAT
- [ ] Asterisk instalado con PJSIP
- [ ] `chan_sip` desactivado

### Twilio Console

- [ ] Trunk creado con nombre descriptivo
- [ ] Trunk SID anotado
- [ ] Termination URI configurada
- [ ] IP ACL creada con IP pública del servidor
- [ ] Origination URI configurada con IP pública del servidor
- [ ] DID asociado al trunk
- [ ] Verificar que no hay errores en Twilio Debugger

### Asterisk

- [ ] `pjsip.conf` personalizado con IP pública y dominio Twilio
- [ ] `extensions.conf` personalizado con variables globales
- [ ] `rtp.conf` configurado con rango de puertos
- [ ] NAT correctamente configurado (si aplica)
- [ ] `pjsip show transports` muestra transport-udp
- [ ] `pjsip show endpoints` muestra twilio-trunk y extensiones
- [ ] `pjsip show aors` muestra contacto Twilio
- [ ] `pjsip show identifies` muestra IPs de Twilio
- [ ] Extensión 1001 se registra desde softphone

### Firewall

- [ ] Puerto 5060/UDP abierto para IPs Twilio signaling
- [ ] Puertos 10000-20000/UDP abierto para 168.86.128.0/18
- [ ] Security group del cloud provider configurado (si aplica)

### Pruebas funcionales

- [ ] Llamada saliente: extensión → celular (audio OK)
- [ ] Llamada entrante: celular → DID → extensión (audio OK)
- [ ] Echo test (*60) funciona
- [ ] Caller ID correcto en ambas direcciones
- [ ] DTMF funciona
- [ ] Llamada dura más de 60 segundos sin caerse

### Post-activación

- [ ] Monitorear logs por 24-48 horas
- [ ] Verificar CDRs en Asterisk y Twilio
- [ ] Documentar la configuración final

---

## 10. Anexos

### Anexo A: Secure Trunking (TLS + SRTP)

Para habilitar cifrado, modificar:

**En Twilio Console:**
1. Trunk > General > Habilitar "Secure Trunking"

**En pjsip.conf:**
```ini
[transport-tls]
type = transport
protocol = tls
bind = 0.0.0.0:5061
cert_file = /etc/asterisk/keys/asterisk.pem
priv_key_file = /etc/asterisk/keys/asterisk.key
method = tlsv1_2

[twilio-trunk]
type = endpoint
transport = transport-tls
media_encryption = sdes
; ... resto igual
```

**Firewall adicional:**
- Abrir puerto 5061/TCP (TLS SIP)

### Anexo B: Autenticación por Credential List

Si prefieres usar usuario/contraseña en vez de IP ACL:

**En Twilio Console:**
1. Trunk > Termination > Authentication > Credential Lists
2. Crear lista con usuario y contraseña

**En pjsip.conf:**
```ini
[twilio-trunk-auth]
type = auth
auth_type = userpass
username = TU_USUARIO_TWILIO
password = TU_PASSWORD_TWILIO

[twilio-trunk]
type = endpoint
; ... agregar:
outbound_auth = twilio-trunk-auth
```

### Anexo C: Múltiples DIDs con ruteo diferenciado

Para rutear cada DID a una extensión diferente:

**En Twilio Console:**
- Origination URI sin user-part fijo: `sip:TU_IP:5060`
- Twilio enviará el DID como user-part del INVITE

**En extensions.conf:**
```ini
[from-twilio]
; DID 1 → Ventas
exten => +573001234567,1,Dial(PJSIP/1001&PJSIP/1002,30,tTrR)

; DID 2 → Soporte
exten => +573009876543,1,Dial(PJSIP/1003&PJSIP/1004,30,tTrR)

; Default
exten => _+.,1,Dial(PJSIP/1001,30,tTrR)
```

### Anexo D: Normalización avanzada para otros países

```ini
[outbound-twilio]
; Colombia: 10 dígitos → +57XXXXXXXXXX
exten => _3XXXXXXXXX,1,Goto(outbound-twilio,+57${EXTEN},1)
exten => _60XXXXXXXX,1,Goto(outbound-twilio,+57${EXTEN},1)

; México: 10 dígitos → +52XXXXXXXXXX
exten => _XXXXXXXXXX,1,Goto(outbound-twilio,+52${EXTEN},1)

; USA: 10 dígitos → +1XXXXXXXXXX
exten => _NXXNXXXXXX,1,Goto(outbound-twilio,+1${EXTEN},1)

; Internacional: 00 + código país + número
exten => _00.,1,Goto(outbound-twilio,+${EXTEN:2},1)
```

### Anexo E: Comandos rápidos de referencia

```bash
# === Asterisk CLI ===
asterisk -rvvvvv                          # Conectar al CLI
pjsip show transports                     # Ver transportes
pjsip show endpoints                      # Ver endpoints
pjsip show endpoint twilio-trunk          # Detalle de trunk
pjsip show aors                           # Ver AORs
pjsip show aor twilio-trunk              # Detalle AOR + qualify
pjsip show identifies                     # Ver identifies
pjsip show contacts                       # Ver contactos registrados
pjsip set logger on                       # Activar log SIP
pjsip set logger off                      # Desactivar log SIP
core set verbose 5                        # Verbose máximo
core set debug 5                          # Debug máximo
core reload                               # Recargar todo
module reload res_pjsip.so               # Recargar solo PJSIP
dialplan reload                           # Recargar dialplan
core show channels                        # Llamadas activas
core show channel PJSIP/xxx-00000001     # Detalle de una llamada

# === Linux ===
sudo sngrep -d eth0 port 5060            # Capturar SIP visual
sudo tcpdump -i eth0 port 5060 -n        # Capturar SIP texto
sudo ss -ulnp | grep 5060                # Verificar puerto
dig mi-empresa.pstn.twilio.com           # Resolver DNS
curl -s ifconfig.me                       # Ver IP pública
sudo systemctl status asterisk            # Estado del servicio
sudo systemctl restart asterisk           # Reiniciar
tail -f /var/log/asterisk/messages       # Logs en tiempo real
```

---

## Licencia

Este documento y los archivos de configuración asociados son de uso libre.
Adaptados para integración Twilio Elastic SIP Trunking + Asterisk PJSIP.
