# Guía de Configuración Twilio Elastic SIP Trunking

## Introducción

Esta guía cubre los pasos exactos para configurar un Elastic SIP Trunk en Twilio,
orientado a integrarse con Asterisk PJSIP en modo **trunking puro** (sin registro SIP):

- **Termination** → llamadas salientes desde Asterisk hacia PSTN
- **Origination** → llamadas entrantes desde PSTN hacia Asterisk

---

## Paso 1: Crear el Elastic SIP Trunk

1. Acceder a [console.twilio.com](https://console.twilio.com)
2. Ir a **Elastic SIP Trunking** → **Trunks** → **Create new SIP Trunk**
3. Asignar nombre descriptivo, por ejemplo: `Asterisk-Produccion-MiEmpresa`
4. Click **Create**
5. Anotar el **Trunk SID** (formato `TKxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx`)

```
Trunk SID: TK________________________________
Trunk Name: Asterisk-Produccion-MiEmpresa
Tipo: Elastic SIP Trunking (UDP, no Secure en primera versión)
```

---

## Paso 2: Configurar Termination (Llamadas Salientes desde Asterisk)

La **Termination URI** es el dominio SIP al que Asterisk apuntará para enviar
llamadas hacia la PSTN. Este dominio es único por trunk.

### 2.1 Crear la Termination SIP URI

1. En el trunk creado, ir a **Termination**
2. En **Termination SIP URI**, crear una URI única:
   ```
   miempresa-trunk.pstn.twilio.com
   ```
   > El prefijo (`miempresa-trunk`) debe ser **único globalmente** en Twilio.
   > Recibirás error si ya existe.

3. Click **Save**

Anotar el dominio completo:
```
Termination Domain: miempresa-trunk.pstn.twilio.com
```

Este valor va en `pjsip.conf` como:
```ini
from_domain=miempresa-trunk.pstn.twilio.com
outbound_proxy=sip:miempresa-trunk.pstn.twilio.com;lr
```

Y en `extensions.conf` como:
```ini
TWILIO_TRUNK_DOMAIN=miempresa-trunk.pstn.twilio.com
```

### 2.2 Autenticación por IP ACL (Recomendado para producción inicial)

La IP ACL le dice a Twilio: "confía en las llamadas salientes que vengan de esta IP".
No requiere usuario/contraseña, lo que simplifica la configuración inicial.

1. En **Termination** → **Authentication** → **IP Access Control Lists**
2. Click **Add an IP Access Control List**
3. Click **Create new IP Access Control List**
4. Nombre: `Asterisk-Server-ACL`
5. En **IP Addresses**, click **Add IP Address**:
   - **Friendly Name**: `Servidor Asterisk Principal`
   - **IP Address**: `TU_IP_PUBLICA` (sin máscara para una IP individual)
   - **CIDR Prefix Length**: `/32`
6. Click **Create**
7. Asociar el ACL al trunk: checkbox → **Save**

> **Si Asterisk está detrás de NAT**: la IP que configuras es la IP **pública**
> del servidor (o del NAT gateway), no la IP privada.

### 2.3 Alternativa: Credential List (para referencia)

Si prefieres autenticación digest en lugar de IP ACL:

1. En **Authentication** → **Credential Lists** → **Create new Credential List**
2. Nombre: `Asterisk-Credentials`
3. Agregar un usuario: username + password
4. En `pjsip.conf`, agregar al endpoint `twilio-trunk`:
   ```ini
   auth=twilio-trunk-auth
   ```
   Y crear el objeto auth:
   ```ini
   [twilio-trunk-auth]
   type=auth
   auth_type=userpass
   username=TU_USUARIO
   password=TU_PASSWORD
   realm=miempresa-trunk.pstn.twilio.com
   ```

---

## Paso 3: Configurar Origination (Llamadas Entrantes hacia Asterisk)

La **Origination URI** le dice a Twilio: "cuando llegue una llamada a este trunk,
envíala a este servidor SIP".

### 3.1 Crear la Origination SIP URI

1. En el trunk, ir a **Origination**
2. Click **Add new Origination URI**
3. Configurar:

| Campo | Valor | Descripción |
|-------|-------|-------------|
| **SIP URI** | `sip:entrada@TU_IP_PUBLICA:5060` | URI destino en Asterisk |
| **Priority** | `10` | Menor número = mayor prioridad |
| **Weight** | `10` | Para balanceo si hay múltiples URIs |
| **Friendly Name** | `Asterisk Principal` | Descripción |

> **User-part de la Origination URI:**
> - `entrada`: user-part fijo. Asterisk recibirá `EXTEN=entrada` en el dialplan.
> - Si prefieres que Twilio envíe el DID en el user-part:
>   usar la opción **"Populate user part with the DID number"** disponible en algunos trunks.
>   En ese caso, `EXTEN` será el DID en formato E.164.
>
> **Este proyecto configura ambas variantes** en `extensions.conf`.

4. Click **Add**

Para alta disponibilidad, agregar una segunda URI (failover):
```
sip:entrada@TU_IP_SECUNDARIA:5060  Priority=20  Weight=10
```

### 3.2 URI con FQDN (recomendado sobre IP directa)

Si tienes un FQDN público para tu servidor:
```
sip:entrada@asterisk.miempresa.com:5060
```

Ventaja: si cambia la IP del servidor, solo actualizas el DNS sin tocar Twilio.

---

## Paso 4: Asociar DID al Trunk

1. Ir a **Phone Numbers** → **Active Numbers**
2. Click en el DID que quieres usar (ej: `+15559876543`)
3. En **Voice Configuration**:
   - **Configure With**: `SIP Trunk`
   - **SIP Trunk**: seleccionar `Asterisk-Produccion-MiEmpresa`
4. Click **Save**

Repetir para cada DID que vaya a recibir llamadas por este trunk.

```
DID asociado: +15559876543 → Trunk: Asterisk-Produccion-MiEmpresa
```

---

## Paso 5: Verificación en Twilio

### Probar desde el Log de Twilio

1. Ir a **Monitor** → **Logs** → **SIP Trunking Calls**
2. Hacer una llamada de prueba
3. Verificar que aparece el registro con status `Completed`

### Debugger de Twilio

1. Ir a **Monitor** → **Events** → **Errors**
2. Si hay errores de configuración aparecerán aquí con códigos de error Twilio

### Códigos de error frecuentes de Twilio

| Código | Descripción |
|--------|-------------|
| `13000` | Destino SIP no alcanzable (Origination URI mal configurada) |
| `13001` | IP no autorizada en IP ACL |
| `13002` | Credenciales inválidas (Credential List) |
| `13225` | Codec no soportado (415 desde Asterisk) |
| `13232` | No hay Origination URI configurada |

---

## Paso 6: Firewall — IPs que Twilio usa para enviar tráfico

### IPs de Señalización SIP (Origination desde Twilio hacia Asterisk)

Estas IPs deben tener acceso al puerto **5060/UDP** de tu servidor.

| CIDR | Región |
|------|--------|
| `54.172.60.0/30` | us-east-1 (Virginia) |
| `54.244.51.0/30` | us-west-2 (Oregon) |
| `54.171.127.192/30` | eu-west-1 (Irlanda) |
| `35.156.191.128/30` | eu-central-1 (Frankfurt) |
| `54.65.63.192/30` | ap-northeast-1 (Tokio) |
| `54.169.127.128/30` | ap-southeast-1 (Singapur) |
| `54.252.254.64/30` | ap-southeast-2 (Sydney) |
| `177.71.206.192/30` | sa-east-1 (São Paulo) |

> **Referencia oficial**: https://www.twilio.com/docs/sip-trunking/technical-reference
> Verificar siempre antes de producción que esta lista esté actualizada.

### Media RTP (Twilio → Asterisk)

Twilio envía RTP desde IPs de AWS que pueden ser dinámicas.
**Recomendación**: abrir el rango RTP (10000-20000/UDP) desde `0.0.0.0/0`,
o consultar la documentación oficial de Twilio para rangos de media actualizados.

---

## Resumen de Configuración Twilio

```
Trunk Name:        Asterisk-Produccion-MiEmpresa
Trunk SID:         TK________________________________

TERMINATION:
  SIP URI:         miempresa-trunk.pstn.twilio.com
  Auth:            IP ACL → Asterisk-Server-ACL
  IP en ACL:       TU_IP_PUBLICA/32

ORIGINATION:
  URI:             sip:entrada@TU_IP_PUBLICA:5060
  Priority:        10
  Weight:          10

DID(s) asociados:
  +15559876543     → Trunk: Asterisk-Produccion-MiEmpresa
```
