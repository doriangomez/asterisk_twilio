# Troncal SIP: Twilio Elastic SIP Trunking + Asterisk PJSIP

Solución completa, lista para producción, sin FreePBX ni GUI de terceros.
Implementa llamadas salientes (Asterisk → Twilio → PSTN) y entrantes (PSTN → Twilio → Asterisk).

---

## Arquitectura

```
┌─────────────────────────────────────────────────────────────────────┐
│                        FLUJO DE LLAMADAS                            │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  SALIENTE:                                                          │
│  Extensión SIP ──► Asterisk ──► Twilio Termination URI ──► PSTN    │
│  (1001/1002)      PJSIP         miempresa-trunk.pstn.twilio.com     │
│                   Dialplan                                          │
│                   outbound-twilio                                   │
│                                                                     │
│  ENTRANTE:                                                          │
│  PSTN ──► Twilio ──► Origination URI ──► Asterisk ──► Extensión    │
│           (DID)      sip:entrada@IP:5060  from-twilio   1001/1002   │
│                                           routing                   │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘

┌──────────────────┐     SIP UDP 5060      ┌────────────────────────┐
│  Softphone/Phone │◄──────────────────────►│                        │
│  Extension 1001  │                        │    Asterisk PJSIP      │
│  Extension 1002  │     RTP 10000-20000    │    Ubuntu 22.04/24.04  │
└──────────────────┘◄──────────────────────►│    IP: YOUR_PUBLIC_IP  │
                                            │                        │
                                            └──────────┬─────────────┘
                                                       │
                                              SIP UDP 5060
                                              RTP 10000-20000
                                                       │
                                            ┌──────────▼─────────────┐
                                            │   Twilio Elastic SIP   │
                                            │   Trunking             │
                                            │                        │
                                            │ Termination:           │
                                            │  miempresa-trunk       │
                                            │  .pstn.twilio.com      │
                                            │                        │
                                            │ Origination:           │
                                            │  sip:entrada@IP:5060   │
                                            │                        │
                                            │ Auth: IP ACL           │
                                            └──────────┬─────────────┘
                                                       │
                                                    PSTN
                                               (Llamadas reales)
```

---

## Estructura del Repositorio

```
.
├── README.md                      ← Este archivo
├── asterisk/
│   ├── pjsip.conf                 ← Configuración PJSIP completa
│   ├── rtp.conf                   ← Configuración RTP
│   └── extensions.conf            ← Dialplan completo
├── firewall/
│   ├── ufw-rules.sh               ← Reglas UFW (Ubuntu)
│   ├── iptables-rules.sh          ← Reglas iptables
│   └── nftables-rules.nft         ← Reglas nftables
├── scripts/
│   ├── install-asterisk.sh        ← Instalación Asterisk 20 LTS
│   ├── deploy.sh                  ← Despliegue de configuración
│   ├── validate.sh                ← Validación completa
│   ├── backup.sh                  ← Backup y rollback
│   └── checklist.sh               ← Checklist de salida a producción
├── twilio/
│   └── twilio-setup-guide.md      ← Guía paso a paso en Twilio
└── docs/
    ├── troubleshooting.md         ← Tabla de errores y soluciones
    └── annexes.md                 ← TLS/SRTP, Credential List, HA, etc.
```

---

## Variables a Configurar ANTES de Usar

Antes de copiar cualquier archivo al servidor, reemplaza estas variables:

| Variable | Descripción | Ejemplo |
|----------|-------------|---------|
| `YOUR_PUBLIC_IP` | IP pública del servidor Asterisk | `203.0.113.10` |
| `YOUR_PRIVATE_IP` | IP privada/LAN del servidor | `192.168.1.100` |
| `YOUR_LOCAL_SUBNET` | CIDR de la red local | `192.168.1.0/24` |
| `YOUR_TRUNK_DOMAIN` | Dominio de terminación Twilio | `miempresa-trunk.pstn.twilio.com` |
| `YOUR_CALLER_ID` | Número E.164 autorizado en Twilio | `+15551234567` |
| `YOUR_DID_1` | DID comprado en Twilio | `+15559876543` |

### Reemplazar en masa (Linux sed)

```bash
PUBLIC_IP="203.0.113.10"
PRIVATE_IP="192.168.1.100"
LOCAL_SUBNET="192.168.1.0/24"
TRUNK_DOMAIN="miempresa-trunk.pstn.twilio.com"
CALLER_ID="+15551234567"
DID_1="+15559876543"

sed -i \
  -e "s|YOUR_PUBLIC_IP|${PUBLIC_IP}|g" \
  -e "s|YOUR_PRIVATE_IP|${PRIVATE_IP}|g" \
  -e "s|YOUR_LOCAL_SUBNET|${LOCAL_SUBNET}|g" \
  -e "s|YOUR_TRUNK_DOMAIN|${TRUNK_DOMAIN}|g" \
  -e "s|YOUR_CALLER_ID|${CALLER_ID}|g" \
  -e "s|YOUR_DID_1|${DID_1}|g" \
  asterisk/pjsip.conf asterisk/extensions.conf
```

---

## Guía de Implementación Paso a Paso

### Fase 1: Preparar el servidor Asterisk

```bash
# 1. Clonar/copiar este repositorio al servidor
git clone <URL_REPO> /opt/twilio-asterisk
cd /opt/twilio-asterisk

# 2. Instalar Asterisk 20 LTS
sudo bash scripts/install-asterisk.sh
# Tiempo estimado: 10-20 minutos

# 3. Verificar instalación
asterisk -V
# Salida esperada: Asterisk 20.x.x
```

### Fase 2: Configurar Twilio

Seguir la guía completa en: [`twilio/twilio-setup-guide.md`](twilio/twilio-setup-guide.md)

Resumen:
1. Crear Elastic SIP Trunk en [console.twilio.com](https://console.twilio.com)
2. Configurar Termination URI: `miempresa-trunk.pstn.twilio.com`
3. Crear IP ACL con la IP pública del servidor Asterisk
4. Configurar Origination URI: `sip:entrada@TU_IP:5060`
5. Asociar DID al trunk

### Fase 3: Configurar Asterisk

```bash
# 1. Editar variables en los archivos de configuración
# (o usar el comando sed de la sección anterior)
nano asterisk/pjsip.conf
nano asterisk/extensions.conf

# 2. Verificar que no quedan placeholders
grep -r "YOUR_" asterisk/
# No debe mostrar resultados

# 3. Desplegar configuración
sudo bash scripts/deploy.sh
```

### Fase 4: Configurar Firewall

```bash
# Ubuntu con UFW:
sudo bash firewall/ufw-rules.sh

# O con iptables:
sudo bash firewall/iptables-rules.sh

# O con nftables (Ubuntu 20.04+):
sudo nft -f firewall/nftables-rules.nft
```

### Fase 5: Validación completa

```bash
sudo bash scripts/validate.sh
```

---

## Pruebas Funcionales

### Verificar estado de Asterisk (CLI)

```bash
sudo asterisk -rvvv
```

Desde la consola de Asterisk:

```
# Ver transporte PJSIP
pjsip show transports

# Ver endpoints (trunk + extensiones internas)
pjsip show endpoints

# Ver AORs
pjsip show aors

# Ver identifies (IPs de Twilio mapeadas al endpoint)
pjsip show identifies

# Activar log de señalización SIP
pjsip set logger on

# Verbosidad y debug
core set verbose 5
core set debug 5
```

### Prueba de audio interno (echo test)

Desde cualquier softphone registrado como extensión 1001 o 1002:
- Marcar `*43` → Asterisk reproduce un echo test
- Deberías escuchar tu propia voz con un pequeño retardo
- Confirma que el audio funciona bidireccional entre softphone y Asterisk

### Prueba de llamada saliente

Desde la extensión 1001, marcar un número celular real:
```
# Con prefijo 9 (configurado en este dialplan para Colombia):
9 + 3001234567

# O en E.164 directo:
+573001234567
```

Verificar en el log de Asterisk:
```bash
tail -f /var/log/asterisk/full | grep -E "INVITE|200 OK|Dial|DIALSTATUS"
```

### Prueba de llamada entrante

Llamar desde un celular al DID de Twilio.
Debe sonar en la extensión 1001 (o en el ring group de prueba si configuraste varios DIDs).

### Prueba de originar llamada desde CLI (sin softphone)

```bash
# Originar llamada desde la CLI de Asterisk directamente (útil para tests sin softphone)
sudo asterisk -rx "channel originate PJSIP/+15551234567@twilio-trunk \
  application Playback demo-congrats"
```

### Validar codec negociado

```bash
# En la consola de Asterisk durante una llamada activa:
pjsip show channels
# Buscar la columna "Codec" → debe mostrar "ulaw" o "alaw"

# O activar pjsip logger y buscar en el SDP:
# m=audio 10000 RTP/AVP 0   ← 0=PCMU (ulaw)
# m=audio 10000 RTP/AVP 8   ← 8=PCMA (alaw)
```

### Validar DTMF

En una llamada activa hacia un IVR (ej: banco con menú de opciones):
- Presionar dígitos → el sistema remoto debe responderlos
- En el log de Asterisk buscar: `DTMF begin digit` y `DTMF end digit`
- Modo configurado: `dtmf_mode=rfc4733` (compatible con Twilio)

---

## Configuración de Softphones de Prueba

### Zoiper (gratuito, Windows/Mac/Linux/Android/iOS)

```
SIP Server/Domain: TU_IP_PUBLICA
Username: 1001
Password: CambiarEstaContrasena1001!
Port: 5060
Transport: UDP
```

### Linphone (gratuito, multiplataforma)

```
SIP Address: sip:1001@TU_IP_PUBLICA
Password: CambiarEstaContrasena1001!
Transport: UDP
```

### Configuración ejemplo para X-Lite / Bria

```
Display Name: Extension 1001
Username: 1001
Password: CambiarEstaContrasena1001!
Domain: TU_IP_PUBLICA
Port: 5060
```

---

## Parámetros Clave Explicados

### pjsip.conf — Parámetros críticos

| Parámetro | Valor | Por qué |
|-----------|-------|---------|
| `external_signaling_address` | IP pública | Asterisk la anuncia en headers SIP Via/Contact |
| `external_media_address` | IP pública | Asterisk la anuncia en SDP para que Twilio envíe RTP |
| `direct_media=no` | no | Previene re-INVITE que causa caída a los 30 segundos |
| `rtp_symmetric=yes` | yes | Resuelve NAT simétrico en el flujo RTP |
| `rewrite_contact=yes` | yes | Reescribe Contact con IP pública en respuestas |
| `force_rport=yes` | yes | RFC 3581: detecta NAT en señalización |
| `outbound_proxy` | dominio Twilio;lr | Todo el SIP saliente pasa por la Termination URI |
| `disallow=all` / `allow=ulaw,alaw` | — | Solo PCMU/PCMA, lo único que Twilio soporta |
| `dtmf_mode=rfc4733` | rfc4733 | RFC 2833 telephone-event, compatible con Twilio |

### rtp.conf — Puertos

| Parámetro | Valor | Descripción |
|-----------|-------|-------------|
| `rtpstart` | 10000 | Puerto UDP inicial del rango RTP |
| `rtpend` | 20000 | Puerto UDP final del rango RTP |
| `rtpkeepalive` | 30 | Segundos entre paquetes keepalive de NAT |
| `rtptimeout` | 60 | Segundos sin RTP antes de colgar |

---

## Plan de Rollback

Si algo sale mal después de desplegar:

```bash
# Ver backups disponibles
sudo bash scripts/backup.sh list

# Restaurar último backup
sudo bash scripts/backup.sh restore

# Verificar estado después de restaurar
sudo bash scripts/validate.sh
```

---

## Checklist de Salida a Producción

```bash
sudo bash scripts/checklist.sh
```

---

## Troubleshooting

Ver guía detallada en: [`docs/troubleshooting.md`](docs/troubleshooting.md)

### Errores más frecuentes — acceso rápido

| Error | Causa más probable | Solución rápida |
|-------|-------------------|-----------------|
| `401 Unauthorized` | IP no en ACL Twilio | Verificar IP pública en Twilio IP ACL |
| `415 Unsupported Media Type` | Codec no es PCMU/PCMA | Verificar `allow=ulaw allow=alaw` en endpoint |
| Sin audio | NAT mal configurado | Verificar `external_signaling_address` y `external_media_address` |
| Llamada cae a los 30s | `direct_media=yes` | Poner `direct_media=no` en endpoint twilio-trunk |
| No llega el INVITE | Firewall bloqueando | Abrir 5060/UDP para IPs de señalización Twilio |
| `No matching endpoint` | `identify` incompleto | Agregar la IP de Twilio en `[twilio-trunk-identify]` |
| `504 Gateway Timeout` | Origination URI errónea | Verificar URI y IP en Twilio Console |

---

## Configuración Avanzada

Ver: [`docs/annexes.md`](docs/annexes.md)

- **Anexo A**: TLS/SRTP (Secure SIP Trunking)
- **Anexo B**: Credential List (en lugar de IP ACL)
- **Anexo C**: Alta Disponibilidad con múltiples Origination URIs
- **Anexo D**: Fail2ban para protección SIP
- **Anexo E**: Grabación de llamadas
- **Anexo F**: Monitoreo básico

---

## Puertos a Abrir en Firewall

| Puerto | Protocolo | Dirección | Origen | Descripción |
|--------|-----------|-----------|--------|-------------|
| 22 | TCP | Entrada | Tu IP admin | SSH |
| 5060 | UDP | Entrada | IPs señalización Twilio + LAN | SIP |
| 5060 | UDP | Salida | Cualquier | SIP saliente hacia Twilio |
| 10000-20000 | UDP | Entrada | 0.0.0.0/0 | RTP media |
| 10000-20000 | UDP | Salida | Cualquier | RTP media saliente |

### IPs de señalización Twilio (fuente oficial)

```
54.172.60.0/30     us-east-1 Virginia
54.244.51.0/30     us-west-2 Oregon
54.171.127.192/30  eu-west-1 Irlanda
35.156.191.128/30  eu-central-1 Frankfurt
54.65.63.192/30    ap-northeast-1 Tokio
54.169.127.128/30  ap-southeast-1 Singapur
54.252.254.64/30   ap-southeast-2 Sydney
177.71.206.192/30  sa-east-1 São Paulo
```

> Verificar lista actualizada en:
> https://www.twilio.com/docs/sip-trunking/technical-reference

---

## Requisitos del Sistema

| Componente | Mínimo | Recomendado |
|-----------|--------|-------------|
| OS | Ubuntu 20.04 LTS | Ubuntu 22.04/24.04 LTS |
| CPU | 1 vCPU | 2+ vCPU |
| RAM | 1 GB | 2+ GB |
| Disco | 10 GB | 20+ GB |
| Asterisk | 18 LTS | 20 LTS |
| IP pública | Estática | Estática (o FQDN dinámico) |

---

## Licencia y Créditos

Configuración de referencia para producción.
Verificar siempre las IPs oficiales de Twilio en su documentación antes de desplegar.
