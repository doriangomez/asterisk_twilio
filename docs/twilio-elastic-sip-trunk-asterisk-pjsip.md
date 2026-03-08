# Twilio Elastic SIP Trunk + Asterisk PJSIP (sin FreePBX) - Runbook operativo

## 0) Entregables de esta implementación

- `examples/asterisk/pjsip.conf`
- `examples/asterisk/rtp.conf`
- `examples/asterisk/extensions.conf`
- `scripts/preflight_twilio_asterisk.sh`
- `scripts/install_asterisk_twilio_configs.sh`
- Este runbook: `docs/twilio-elastic-sip-trunk-asterisk-pjsip.md`

Implementación base (estable para arranque):

- Twilio Elastic SIP Trunking
- Asterisk puro + PJSIP
- SIP UDP 5060
- RTP no seguro (UDP)
- Autenticación principal de salida por **IP ACL** en Twilio
- Entrada validada en Asterisk por `identify/match` con IPs oficiales de Twilio
- Codecs: `PCMU/PCMA` (`ulaw/alaw`)

---

## 1) Arquitectura propuesta (simple y mantenible)

```text
Interno SIP (1001) -> Asterisk (PJSIP) -> Twilio Termination -> PSTN
PSTN -> Twilio DID -> Twilio Origination -> Asterisk (contexto from-twilio) -> 1001
```

Separación de responsabilidades:

- **Twilio Termination**: llamadas salientes desde Asterisk hacia PSTN.
- **Twilio Origination**: llamadas entrantes desde PSTN hacia Asterisk.
- Sin registro SIP de trunk (no softphone style). Trunking puro.

---

## 2) Validación previa obligatoria (antes de aplicar)

Ejecuta:

```bash
./scripts/preflight_twilio_asterisk.sh midominio-trunk.pstn.twilio.com +57XXXXXXXXXX +57YYYYYYYYYY
```

Este script valida:

- SO / kernel
- versión de Asterisk
- IP pública detectada
- resolución DNS de `*.pstn.twilio.com`
- formato E.164 de DID/CallerID
- firewall local detectado (ufw/firewalld/nftables)
- escucha en puertos SIP/RTP
- recordatorio de CIDRs oficiales Twilio

### Estado observado en este entorno de trabajo (referencial)

- OS: Linux 6.1.147
- Asterisk en PATH: **no detectado**
- IP pública detectada: `52.73.250.138`
- Firewall local: sin evidencia activa en esta sesión

> En tu servidor real de voz debes repetir el precheck y usar esos valores reales.

---

## 3) Configuración exacta en Twilio Console

## A. Crear Elastic SIP Trunk

1. Voice -> Elastic SIP Trunking -> **Create new Trunk**
2. Nombre sugerido: `prod-asterisk-pjsip-main`
3. Guarda el **Trunk SID** (empieza por `TK...`).
4. Tipo inicial: trunk normal (no secure trunk, ver anexo para TLS/SRTP).

## B. Termination (salida Asterisk -> Twilio -> PSTN)

1. En el trunk, pestaña **Termination**.
2. Define **Termination SIP URI** única, ejemplo:
   - `midominio-trunk.pstn.twilio.com`
3. En autenticación de Termination, usa **IP Access Control Lists**:
   - Crea ACL (ej. `acl-asterisk-prod`)
   - Agrega la IP pública de tu PBX/SBC.
4. No uses registro SIP de trunk para esta fase.

**Importante**: en Asterisk el destino debe usar el dominio de trunk `{example}.pstn.twilio.com` (no URI inválida ni IP inventada).

## C. Origination (entrada PSTN -> Twilio -> Asterisk)

1. En pestaña **Origination**, agrega al menos 1 URI:
   - `sip:entrada@TU_FQDN_PUBLICO:5060`
   - o `sip:+57XXXXXXXXXX@TU_FQDN_PUBLICO:5060`
2. Si agregas varias rutas:
   - asigna `Priority` (menor = preferida)
   - asigna `Weight` para balance dentro de misma prioridad.
3. Define explícitamente qué `user-part` esperas en Asterisk:
   - fijo: `entrada`
   - o DID dinámico.

## D. Números (DID)

1. Asocia tus números de Twilio al trunk.
2. Documenta el mapeo:
   - DID `+57XXXXXXXXXX` -> contexto `from-twilio` -> destino interno `1001`.

## E. Red y seguridad Twilio (oficial)

Referencia oficial:

- https://www.twilio.com/docs/sip-trunking/ip-addresses

CIDRs de señalización Twilio (SIP):

- `54.172.60.0/30`
- `54.244.51.0/30`
- `54.171.127.192/30`
- `35.156.191.128/30`
- `54.65.63.192/30`
- `54.169.127.128/30`
- `54.252.254.64/30`
- `177.71.206.192/30`

Media Twilio (RTP):

- `168.86.128.0/18` (fuente Twilio)
- Puertos fuente Twilio típicamente `UDP 10000-60000`

---

## 4) Configuración en Asterisk (PJSIP puro)

Archivos ya listos:

- `examples/asterisk/pjsip.conf`
- `examples/asterisk/rtp.conf`
- `examples/asterisk/extensions.conf`

## A. Editar placeholders obligatorios

En `pjsip.conf`:

- `REEMPLAZAR_IP_O_FQDN_PUBLICO`
- `REEMPLAZAR_TRUNK_TERMINATION_URI`
- `CAMBIAR_POR_PASSWORD_FUERTE_1001`

En `extensions.conf`:

- `REEMPLAZAR_TRUNK_TERMINATION_URI`
- `OUTBOUND_CLI` (debe estar permitido/verificado en Twilio)
- `REEMPLAZAR_DID_TWILIO`
- `REEMPLAZAR_DID_SOLO_DIGITOS`

## B. Despliegue con backup (sin sobreescribir a ciegas)

```bash
sudo ./scripts/install_asterisk_twilio_configs.sh
```

Hace backup timestamp de `pjsip.conf`, `rtp.conf`, `extensions.conf` en:

`/etc/asterisk/backup_twilio_YYYYmmdd_HHMMSS/`

## C. Recarga Asterisk

```bash
asterisk -rx "pjsip reload"
asterisk -rx "dialplan reload"
asterisk -rx "module reload res_rtp_asterisk.so"
```

---

## 5) Firewall (producción inicial)

Abrir en la PBX:

- SIP: `UDP/5060` desde CIDRs de signaling Twilio
- RTP local Asterisk: `UDP/10000-20000` desde `168.86.128.0/18`
- (Opcional) SIP internos LAN hacia PBX desde subred corporativa

> Si tu cloud usa Security Groups/NACL, abrir también ahí.

### Ejemplo UFW

```bash
sudo ufw allow proto udp from 54.172.60.0/30 to any port 5060
sudo ufw allow proto udp from 54.244.51.0/30 to any port 5060
sudo ufw allow proto udp from 54.171.127.192/30 to any port 5060
sudo ufw allow proto udp from 35.156.191.128/30 to any port 5060
sudo ufw allow proto udp from 54.65.63.192/30 to any port 5060
sudo ufw allow proto udp from 54.169.127.128/30 to any port 5060
sudo ufw allow proto udp from 54.252.254.64/30 to any port 5060
sudo ufw allow proto udp from 177.71.206.192/30 to any port 5060
sudo ufw allow proto udp from 168.86.128.0/18 to any port 10000:20000
```

### Ejemplo firewalld

```bash
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="54.172.60.0/30" port protocol="udp" port="5060" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="54.244.51.0/30" port protocol="udp" port="5060" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="54.171.127.192/30" port protocol="udp" port="5060" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="35.156.191.128/30" port protocol="udp" port="5060" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="54.65.63.192/30" port protocol="udp" port="5060" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="54.169.127.128/30" port protocol="udp" port="5060" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="54.252.254.64/30" port protocol="udp" port="5060" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="177.71.206.192/30" port protocol="udp" port="5060" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="168.86.128.0/18" port protocol="udp" port="10000-20000" accept'
sudo firewall-cmd --reload
```

### Ejemplo nftables (snippet)

```nft
table inet filter {
  chain input {
    type filter hook input priority 0; policy drop;
    iif lo accept
    ct state established,related accept

    ip saddr {54.172.60.0/30,54.244.51.0/30,54.171.127.192/30,35.156.191.128/30,54.65.63.192/30,54.169.127.128/30,54.252.254.64/30,177.71.206.192/30} udp dport 5060 accept
    ip saddr 168.86.128.0/18 udp dport 10000-20000 accept
  }
}
```

---

## 6) Operación esperada (flujo exacto)

### Saliente

1. Extensión SIP `1001` marca `9+numero`.
2. Dialplan `interno` llama subrutina `outbound-twilio`.
3. Se normaliza a E.164 (incluye ejemplo Colombia).
4. `Dial(PJSIP/${NORM}@twilio-termination-endpoint)`.
5. Twilio enruta PSTN por Termination URI del trunk.

### Entrante

1. Llamada llega al DID de Twilio.
2. Twilio usa Origination SIP URI configurada.
3. Asterisk recibe en `from-twilio`.
4. `from-twilio` enruta a `inbound-map`.
5. Destino prueba: extensión `1001`.

---

## 7) Comandos de prueba y validación

## Asterisk CLI base

```bash
asterisk -rvvv
pjsip show transports
pjsip show endpoints
pjsip show aors
pjsip show identifies
core set verbose 5
core set debug 5
pjsip set logger on
```

Validar codec y RTP:

```bash
rtp set debug on
core show channel <canal_activo>
```

## Pruebas funcionales

1. **Saliente**: 1001 marca `9+57XXXXXXXXXX` o `9+1NXXNXXXXXX`.
2. **Entrante**: desde celular al DID Twilio.
3. Confirmar:
   - audio bidireccional
   - Caller ID correcto
   - codec negociado (`ulaw/alaw`)
   - DTMF (prueba contra IVR: pulsar 1/2/3)

## Pruebas de red

```bash
getent ahosts midominio-trunk.pstn.twilio.com
ss -lunp | rg ":(5060|10000|20000)\b"
```

Buscar problemas de NAT/contact:

- `Contact` privado (10.x/172.16/192.168) hacia Internet
- ACK que no retorna al destino correcto
- INVITE/200 OK con SDP de IP privada

---

## 8) Troubleshooting (tabla rápida)

| Sintoma | Causa probable | Donde mirar | Correccion |
|---|---|---|---|
| `Could not create dialog to invalid URI` | Dial string mal formada o sin dominio de trunk | CLI Asterisk + `pjsip set logger on` | Usar `Dial(PJSIP/+E164@twilio-termination-endpoint)` y AOR con `contact=sip:{trunk}.pstn.twilio.com` |
| `401 Unauthorized` | Twilio no confia origen o auth esperada distinta | Twilio trunk logs + SIP trace | Revisar IP ACL y/o Credential List; validar IP publica real de PBX |
| `407 Proxy Authentication Required` | Twilio solicita credenciales y PBX no las envia | SIP trace | Si usas Credential List, crear `auth` en PJSIP; en esta version usar IP ACL |
| `408 Request Timeout` | Firewall/NAT bloqueando respuesta o host no accesible | `pjsip set logger on`, firewall, cloud SG | Abrir SIP/RTP, revisar FQDN/IP y reachability |
| `504 Request Timeout` | Ruta Twilio->PBX o PBX->Twilio no responde a tiempo | Twilio debugger + Asterisk logs | Verificar Origination URI, puertos y DNS |
| `415 Unsupported Media Type` | Oferta SDP sin `PCMU/PCMA` | SDP en SIP logger | `disallow=all`, `allow=ulaw,alaw` en endpoints trunk/inbound |
| Llamada entra pero sin audio | RTP bloqueado/NAT incorrecto | `rtp set debug on`, SDP, firewall | Configurar `external_media_address`, abrir `UDP 10000-20000`, permitir `168.86.128.0/18` |
| Llamada cae a 20-30s | Contact/Via/SDP privados o ACK/ruteo roto | SIP logger + packet capture | Ajustar `rewrite_contact`, `force_rport`, `rtp_symmetric`, NAT/firewall |
| Llamada no llega a Asterisk | Origination URI mal, DID no asociado, firewall | Twilio console + SIP trace | Corregir URI `sip:user@fqdn:5060`, asociar DID al trunk, abrir puertos |
| INVITE llega pero endpoint no matchea | `identify` incompleto o `endpoint_identifier_order` incorrecto | `pjsip show identifies` + logs | Completar `match=` con CIDRs oficiales y usar `endpoint_identifier_order=ip,...` |

---

## 9) Rollback plan

1. Ubica backup creado por script:
   - `/etc/asterisk/backup_twilio_YYYYmmdd_HHMMSS/`
2. Restaurar:

```bash
sudo cp -a /etc/asterisk/backup_twilio_YYYYmmdd_HHMMSS/pjsip.conf /etc/asterisk/pjsip.conf
sudo cp -a /etc/asterisk/backup_twilio_YYYYmmdd_HHMMSS/rtp.conf /etc/asterisk/rtp.conf
sudo cp -a /etc/asterisk/backup_twilio_YYYYmmdd_HHMMSS/extensions.conf /etc/asterisk/extensions.conf
asterisk -rx "pjsip reload"
asterisk -rx "dialplan reload"
asterisk -rx "module reload res_rtp_asterisk.so"
```

---

## 10) Checklist final de salida a producción

- [ ] Trunk creado y Trunk SID documentado
- [ ] Termination URI configurada y probada
- [ ] IP ACL en Twilio con IP pública real de PBX
- [ ] Origination URI apunta a FQDN/IP pública correcta
- [ ] DID(s) asociados al trunk correcto
- [ ] `pjsip.conf` con `external_*` y `identify` correctos
- [ ] Codecs solo `ulaw/alaw`
- [ ] Firewall local + cloud SG/NACL abiertos
- [ ] Prueba saliente OK (audio, CID, codec)
- [ ] Prueba entrante OK (ruteo DID/user-part)
- [ ] DTMF validado
- [ ] SIP/RTP trazas limpias (sin Contact privado hacia Internet)

---

## 11) Anexo A - Migrar a Credential List (opcional)

Si quieres auth por usuario/clave en Termination:

1. En Twilio, crea Credential List y asóciala al trunk.
2. En Asterisk agrega:
   - objeto `auth` (username/password)
   - referencia `outbound_auth=<auth-name>` en endpoint de trunk.
3. Mantén igualmente el destino de marcado en `{trunk}.pstn.twilio.com`.

---

## 12) Anexo B - Migrar a Secure Trunking (TLS/SRTP)

Para siguiente fase:

- SIP TLS por `5061`
- SRTP habilitado
- certificados válidos en SBC/PBX
- ajustes PJSIP de transporte TLS y cifrado RTP

Recomendación: primero estabilizar UDP/RTP base (este runbook), luego migrar por etapas.
