# 03. Configuración en Twilio

Pasos exactos para configurar el Elastic SIP Trunk en Twilio Console.

## A. Crear el Elastic SIP Trunk

1. Ir a **Console** → **Elastic SIP Trunking** → **Trunks**
2. **Create new Trunk**
3. Nombre: `asterisk-produccion` (o descriptivo)
4. **Create**
5. Anotar el **Trunk SID** (empieza con `TR`)

**Tipo**: Trunk normal (no Secure Trunk para primera versión).

---

## B. Termination (llamadas salientes: Asterisk → Twilio → PSTN)

### B.1 Termination SIP URI

1. En el trunk → pestaña **Termination**
2. **Add new Termination SIP URI**
3. Formato: `midominio-trunk.pstn.twilio.com`
   - Reemplaza `midominio-trunk` por un identificador único (ej: `miempresa-asterisk`)
   - Ejemplo final: `miempresa-asterisk.pstn.twilio.com`
4. **Save**

**Importante**: Esta URI es el dominio al que Asterisk enviará las INVITEs salientes. El Request-URI debe ser `sip:+NUMERO@TU_TERMINATION_URI`.

### B.2 Autenticación por IP ACL

1. **IP Access Control Lists** → **Create new**
2. Nombre: `asterisk-ip-acl`
3. **Add IP**: ingresar la IP pública del servidor Asterisk
   - Ejemplo: `203.0.113.50`
   - Para rango: `203.0.113.0/24` (si tienes IPs variables)
4. **Save**
5. En **Termination** del trunk → **Authentication** → asociar la IP ACL `asterisk-ip-acl`

**Resultado**: Solo tráfico desde esa IP será aceptado para terminación.

---

## C. Origination (llamadas entrantes: PSTN → Twilio → Asterisk)

1. En el trunk → pestaña **Origination**
2. **Add new Origination SIP URI**
3. Formato:
   - Con FQDN: `sip:entrada@asterisk.midominio.com:5060`
   - Con IP: `sip:entrada@203.0.113.50:5060`
4. **Priority**: 10 (menor = más prioridad)
5. **Weight**: 10
6. **Save**

**User-part**: `entrada` (o el que prefieras). Llegará en el Request-URI y puede usarse en dialplan.

**Múltiples rutas**: Si configuras varias, Twilio usará prioridad y weight para failover.

---

## D. Números (DIDs)

1. En el trunk → pestaña **Phone Numbers**
2. **Associate Phone Numbers** → seleccionar el DID comprado
3. **Associate**

**Documentar**: DID `+573001234567` → contexto `from-twilio` en Asterisk.

---

## E. Red y seguridad

### Puertos a abrir en tu firewall (hacia internet)

| Puerto | Protocolo | Uso |
|--------|-----------|-----|
| 5060 | UDP | SIP signaling |
| 10000-20000 | UDP | RTP (ajustar según `rtp.conf`) |

### IPs de Twilio (referencia oficial)

Twilio recomienda usar el **FQDN de terminación** en lugar de IPs directas. Para **Origination**, Twilio envía desde sus gateways. Para validar tráfico entrante en Asterisk, usa las IPs oficiales:

**Signaling (SIP)** – rangos regionales (Twilio docs: sip-trunking/ip-addresses):

| Región | Rango |
|--------|-------|
| North America Virginia | 54.172.60.0/30 |
| North America Oregon | 54.244.51.0/30 |
| Europe Ireland | 54.171.127.192/30 |
| Europe Frankfurt | 35.156.191.128/30 |
| Asia-Pacific Tokyo | 54.65.63.192/30 |
| Asia-Pacific Singapore | 54.169.127.128/30 |
| Asia-Pacific Sydney | 54.252.254.64/30 |
| South America São Paulo | 177.71.206.192/30 |

**Media (RTP)** – rango global:

- **168.86.128.0/18** (puertos 10000-60000 UDP)

**Nota**: Consulta siempre la documentación oficial de Twilio para IPs actualizadas: https://www.twilio.com/docs/sip-trunking/ip-addresses

---

## Resumen de valores a documentar

| Parámetro | Valor |
|----------|-------|
| Trunk SID | `TRxxxxxxxx...` |
| Termination URI | `midominio-trunk.pstn.twilio.com` |
| Origination URI | `sip:entrada@TU_FQDN:5060` |
| IP ACL | IP pública de Asterisk |
| DID asociado | `+573001234567` |
