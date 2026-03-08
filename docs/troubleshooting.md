# Guía de Troubleshooting — Twilio Elastic SIP Trunking + Asterisk PJSIP

## Cómo activar el debug antes de diagnosticar

```bash
# Consola interactiva de Asterisk con máxima verbosidad
sudo asterisk -rvvvvv

# Desde la consola de Asterisk:
pjsip set logger on         # Log de señalización PJSIP (SIP headers completos)
core set verbose 5          # Verbosidad máxima del dialplan
core set debug 5            # Debug de módulos internos

# Ver logs en tiempo real (desde shell Linux)
tail -f /var/log/asterisk/full

# Ver solo eventos SIP
tail -f /var/log/asterisk/full | grep -E "INVITE|BYE|OPTIONS|REGISTER|Via|Contact|SDP"
```

---

## Tabla de Problemas y Soluciones

### 1. `Could not create dialog to invalid URI`

| Campo | Detalle |
|-------|---------|
| **Síntoma** | Error en CLI de Asterisk al intentar marcar hacia el trunk. La llamada no llega a Twilio. |
| **Causa** | La URI en el Dial() o en el `contact` del AOR es inválida o mal formada. |
| **Dónde mirar** | `asterisk -rx "pjsip show aors"`, revisar el campo `contact` del AOR `twilio-trunk-aor` |
| **Cómo corregir** | Verificar que `contact=sip:miempresa-trunk.pstn.twilio.com` esté bien escrito. Verificar que `outbound_proxy=sip:miempresa-trunk.pstn.twilio.com;lr` tenga el `;lr` al final. Verificar que el DNS del dominio resuelve: `host miempresa-trunk.pstn.twilio.com` |

**Diagnóstico rápido:**
```bash
host miempresa-trunk.pstn.twilio.com
asterisk -rx "pjsip show aors"
# Buscar: twilio-trunk-aor → Contact debe mostrar sip:miempresa-trunk.pstn.twilio.com
```

---

### 2. `401 Unauthorized`

| Campo | Detalle |
|-------|---------|
| **Síntoma** | Twilio responde 401 a las llamadas salientes de Asterisk. |
| **Causa principal** | La IP pública de Asterisk no está en la IP ACL de Twilio. O se usa Credential List pero `auth` no está configurado en PJSIP. |
| **Dónde mirar** | Twilio Console → Elastic SIP Trunking → Tu Trunk → Termination → IP ACL. Log de Asterisk con `pjsip set logger on`. |
| **Cómo corregir** | Verificar que la IP pública real del servidor está en la ACL. Si el servidor está detrás de NAT, la IP en la ACL debe ser la IP del NAT gateway, no la privada. Si usas Credential List: agregar `auth=twilio-trunk-auth` al endpoint y el objeto `[twilio-trunk-auth]` en pjsip.conf. |

**Diagnóstico:**
```bash
curl -s ifconfig.me   # IP pública del servidor → esta debe estar en el ACL de Twilio
```

---

### 3. `407 Proxy Authentication Required`

| Campo | Detalle |
|-------|---------|
| **Síntoma** | Twilio devuelve 407 en lugar de 401. La llamada no pasa. |
| **Causa** | Twilio usa 407 cuando el challenge es del proxy (vs 401 que es del servidor final). Ocurre cuando la IP no está en el ACL o las credenciales de Credential List son incorrectas. |
| **Dónde mirar** | Log PJSIP con `pjsip set logger on`. Ver el header `Proxy-Authenticate`. |
| **Cómo corregir** | Igual que el caso 401. Si ya tienes IP ACL configurada, verificar que el `outbound_proxy=sip:dominio;lr` apunta al dominio correcto de terminación. |

---

### 4. `408 Request Timeout`

| Campo | Detalle |
|-------|---------|
| **Síntoma** | El INVITE sale de Asterisk pero nunca hay respuesta de Twilio. La llamada falla por timeout. |
| **Causa probable** | El tráfico SIP saliente de Asterisk está siendo bloqueado por firewall (salida). O el dominio de Twilio no resuelve. O `outbound_proxy` apunta a un dominio incorrecto. |
| **Dónde mirar** | `pjsip set logger on` — ¿Se ve el INVITE salir? ¿Hay retransmisiones? `tail -f /var/log/asterisk/full`. |
| **Cómo corregir** | Verificar que el firewall local permite UDP saliente al puerto 5060. Verificar DNS: `host miempresa-trunk.pstn.twilio.com`. Verificar `outbound_proxy` en pjsip.conf. |

**Diagnóstico:**
```bash
host miempresa-trunk.pstn.twilio.com
# Si no resuelve: problema de DNS → verificar /etc/resolv.conf
# Si resuelve: problema de firewall o enrutamiento saliente
```

---

### 5. `504 Server Timeout / Gateway Timeout`

| Campo | Detalle |
|-------|---------|
| **Síntoma** | Twilio responde 504 a las llamadas entrantes (cuando Asterisk no responde al INVITE de Twilio). |
| **Causa** | Asterisk no recibe el INVITE de Twilio, o lo recibe pero no lo procesa. El firewall bloquea el SIP entrante desde las IPs de Twilio. |
| **Dónde mirar** | Logs de Asterisk — ¿aparece el INVITE de Twilio? Si no aparece: es firewall. Si aparece pero falla: es configuración PJSIP. |
| **Cómo corregir** | Abrir puerto 5060/UDP para las IPs de señalización de Twilio (ver `firewall/ufw-rules.sh`). Verificar que `[twilio-trunk-identify]` tiene las IPs correctas. |

**Diagnóstico:**
```bash
# Capturar paquetes SIP entrantes
sudo tcpdump -i any -n udp port 5060 -A 2>/dev/null | head -100
# Si no aparece nada de las IPs de Twilio: firewall está bloqueando
```

---

### 6. `415 Unsupported Media Type`

| Campo | Detalle |
|-------|---------|
| **Síntoma** | La llamada sale hacia Twilio pero Twilio responde 415. La llamada no conecta. |
| **Causa** | El SDP enviado por Asterisk no incluye PCMU (ulaw) ni PCMA (alaw). Twilio solo soporta estos dos codecs en Elastic SIP Trunking. |
| **Dónde mirar** | `pjsip set logger on` → buscar el SDP en el INVITE saliente. Ver qué codecs se ofrecen en la sección `m=audio`. |
| **Cómo corregir** | En `pjsip.conf`, endpoint `twilio-trunk`, verificar: `disallow=all`, `allow=ulaw`, `allow=alaw`. Hacer `module reload res_pjsip.so` después. |

**SDP correcto esperado:**
```
m=audio 10000 RTP/AVP 0 8
a=rtpmap:0 PCMU/8000
a=rtpmap:8 PCMA/8000
```
Si ves `a=rtpmap:9 G722` o `a=rtpmap:3 GSM` en la oferta: hay codecs adicionales habilitados.

---

### 7. Llamada entra pero sin audio (one-way o sin audio)

| Campo | Detalle |
|-------|---------|
| **Síntoma** | La llamada conecta (escuchas el ringback o la extensión contesta) pero no hay audio, o solo escuchas en un sentido. |
| **Causa más común** | Problema de NAT. Asterisk anuncia su IP privada en el SDP en lugar de la IP pública. Twilio envía RTP a la IP privada y no llega al servidor. |
| **Dónde mirar** | `pjsip set logger on` → ver el SDP en el 200 OK (llamada saliente) o en el INVITE (llamada entrante). ¿La IP en `c=IN IP4 X.X.X.X` es pública o privada? |
| **Cómo corregir** | Verificar en pjsip.conf: `external_signaling_address=TU_IP_PUBLICA`, `external_media_address=TU_IP_PUBLICA`, `direct_media=no`, `rtp_symmetric=yes`. Si están mal: corregir y recargar PJSIP. |

**SDP correcto (IP pública en c=):**
```
c=IN IP4 203.0.113.10   ← debe ser la IP PÚBLICA, no la privada
```
**SDP incorrecto (IP privada → sin audio):**
```
c=IN IP4 192.168.1.100  ← Twilio no puede enviar RTP a esta IP
```

---

### 8. Llamada dura ~20-30 segundos y se cae

| Campo | Detalle |
|-------|---------|
| **Síntoma** | La llamada conecta y tiene audio, pero a los 20-30 segundos se cae sola con un BYE. |
| **Causa** | Asterisk envía un re-INVITE para establecer media directa (`direct_media=yes` o no configurado). Twilio no puede alcanzar la IP privada del Contact de Asterisk y falla. O el re-INVITE en sí es rechazado por Twilio. |
| **Dónde mirar** | `pjsip set logger on` → buscar el re-INVITE que se envía ~30 segundos después del 200 OK. |
| **Cómo corregir** | `direct_media=no` en el endpoint `twilio-trunk` es **obligatorio**. También verificar `rewrite_contact=yes` y `force_rport=yes`. |

---

### 9. Llamada ni llega a Asterisk (silencio total)

| Campo | Detalle |
|-------|---------|
| **Síntoma** | Al llamar al DID de Twilio, no pasa nada. No hay registro en los logs de Asterisk. Twilio puede reportar error en sus logs. |
| **Causa** | La Origination SIP URI en Twilio apunta a la IP/puerto incorrecto. El firewall bloquea el INVITE entrante de Twilio. La IP pública del servidor cambió y no se actualizó en Twilio. |
| **Dónde mirar** | Twilio Console → Monitor → SIP Trunking Calls → ver el error. `tcpdump -i any -n udp port 5060` en el servidor. |
| **Cómo corregir** | Verificar Origination URI en Twilio. Verificar firewall (IPs de señalización Twilio en whitelist). Verificar IP pública actual del servidor. |

---

### 10. Asterisk recibe INVITE pero no lo asocia al endpoint correcto

| Campo | Detalle |
|-------|---------|
| **Síntoma** | El INVITE de Twilio llega a Asterisk (visible en tcpdump), pero Asterisk responde 401 o no lo procesa correctamente. En el log aparece "No matching endpoint found". |
| **Causa** | El objeto `[twilio-trunk-identify]` no tiene la IP de origen del INVITE de Twilio. Twilio puede usar diferentes IPs según la región. |
| **Dónde mirar** | `pjsip set logger on` → ver la IP de origen del INVITE de Twilio. `asterisk -rx "pjsip show identifies"`. |
| **Cómo corregir** | Agregar la IP de origen que llega de Twilio al `[twilio-trunk-identify]` en pjsip.conf. Las IPs de señalización de Twilio son fijas por región (ver lista en pjsip.conf sección 4). |

**Diagnóstico:**
```bash
# Ver de qué IP viene el INVITE de Twilio
sudo tcpdump -i any -n "udp port 5060" -A 2>/dev/null | grep -E "^(From|Via|INVITE)" | head -20

# Buscar "No matching endpoint" en logs
grep "No matching endpoint" /var/log/asterisk/full | tail -20
```

---

## Comandos de diagnóstico rápido

```bash
# === ASTERISK CLI ===
sudo asterisk -rvvvvv

# En la consola de Asterisk:
pjsip set logger on
core set verbose 5
pjsip show transports
pjsip show endpoints
pjsip show aors
pjsip show identifies
pjsip show channels
core show channels

# Originar llamada de prueba desde la CLI (reemplazar número y endpoint):
channel originate PJSIP/+15551234567@twilio-trunk application Playback demo-echotest

# === DESDE LINUX SHELL ===

# Ver logs en tiempo real
tail -f /var/log/asterisk/full

# Capturar tráfico SIP (instalar: apt install tcpdump)
sudo tcpdump -i any -n udp port 5060 -w /tmp/sip-debug.pcap
# Abrir el .pcap con Wireshark para análisis detallado

# Verificar puertos escuchando
ss -ulnp | grep -E "5060|1000[0-9]"

# Verificar IP pública
curl -s ifconfig.me

# Verificar DNS de Twilio
host miempresa-trunk.pstn.twilio.com
nslookup pstn.twilio.com

# Verificar que PJSIP está cargado
asterisk -rx "module show like pjsip"

# Recargar solo PJSIP (sin reiniciar Asterisk)
asterisk -rx "module reload res_pjsip.so"
asterisk -rx "module reload res_pjsip_session.so"

# Recargar solo dialplan
asterisk -rx "dialplan reload"

# Reiniciar Asterisk completo
sudo systemctl restart asterisk
```

---

## Análisis de Logs: Qué buscar

### Llamada saliente exitosa — secuencia esperada

```
-- Executing [+15551234567@outbound-twilio:1] NoOp()
-- Executing [+15551234567@outbound-twilio:2] Set()
-- Executing [+15551234567@outbound-twilio:3] Dial(PJSIP/+15551234567@twilio-trunk,60,tT)
<--- Transmitting to Twilio --->
INVITE sip:+15551234567@miempresa-trunk.pstn.twilio.com SIP/2.0
...
<--- Received from Twilio --->
SIP/2.0 100 Trying
SIP/2.0 183 Session Progress
SIP/2.0 200 OK
-- Connected line on ...
```

### Llamada saliente con error 401 — qué indica

```
<--- Received from Twilio --->
SIP/2.0 401 Unauthorized
WWW-Authenticate: Digest realm="miempresa-trunk.pstn.twilio.com", ...
→ CAUSA: IP no está en la ACL de Twilio, o credenciales incorrectas
```

### Llamada entrante exitosa — secuencia esperada

```
<--- Received from Twilio --->
INVITE sip:entrada@TU_IP:5060 SIP/2.0
From: <sip:+15551111111@pstn.twilio.com>
...
-- Executing [entrada@from-twilio:1] NoOp()
-- Executing [entrada@from-twilio:5] Goto(from-twilio-routing,+15559876543,1)
-- Executing [+15559876543@from-twilio-routing:1] Dial(PJSIP/1001,30)
-- Called 1001
-- PJSIP/1001-00000001 answered
```
