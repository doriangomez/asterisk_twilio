# Anexos — Configuración Avanzada

## Anexo A: Migración a TLS/SRTP (Secure SIP Trunking)

### Cuándo usar Secure SIP Trunking

- Cuando la regulación exige cifrado de señalización y media
- En entornos donde el tráfico SIP atraviesa redes no confiables
- Twilio llama a esto "Secure Trunking": SIP sobre TLS + SRTP para media

### Requisitos previos

1. Certificado TLS válido para el FQDN de tu servidor (ej: Let's Encrypt)
2. Asterisk compilado con soporte para SRTP: `make menuselect` → habilitar `res_srtp`
3. Puerto 5061/TCP abierto en firewall (SIP sobre TLS)

### Cambios en pjsip.conf para TLS

```ini
; Agregar un transporte TLS
[transport-tls]
type=transport
protocol=tls
bind=0.0.0.0:5061
cert_file=/etc/letsencrypt/live/asterisk.miempresa.com/fullchain.pem
priv_key_file=/etc/letsencrypt/live/asterisk.miempresa.com/privkey.pem
method=tlsv1_2          ; Solo TLS 1.2 o superior
verify_server=no        ; Para la trunk de Twilio (su cert es de Twilio)
; En producción con cert verificable: verify_server=yes

; En el endpoint twilio-trunk, cambiar:
[twilio-trunk]
transport=transport-tls
; y media_encryption para SRTP:
media_encryption=sdes    ; SDES-SRTP (Simple DTLS)
; Twilio soporta SDES para SRTP en Secure Trunking
```

### Cambios en Twilio para Secure Trunking

1. En el trunk de Twilio, al crear la Origination/Termination URI, usar `sips:` en lugar de `sip:`
2. Habilitar "Secure Trunking" en la configuración del trunk

---

## Anexo B: Migración a Credential List (en lugar de IP ACL)

Útil cuando:
- Asterisk tiene IP dinámica (no puedes predecir la IP)
- Múltiples servidores Asterisk comparten el mismo trunk

### Configuración en Twilio

1. Elastic SIP Trunking → Trunk → Termination → Authentication
2. Crear Credential List con usuario/contraseña
3. Asociar al trunk

### Cambios en pjsip.conf

```ini
; Agregar objeto auth para el trunk
[twilio-trunk-auth]
type=auth
auth_type=userpass
username=TU_USUARIO_TWILIO
password=TU_PASSWORD_TWILIO
realm=miempresa-trunk.pstn.twilio.com

; En el endpoint twilio-trunk, agregar:
[twilio-trunk]
; ... resto de config igual ...
auth=twilio-trunk-auth          ; Para autenticación saliente
outbound_auth=twilio-trunk-auth ; Explícito para salida
```

---

## Anexo C: Alta Disponibilidad con Múltiples Origination URIs

Para failover automático si el servidor principal cae:

### En Twilio

Agregar dos Origination SIP URIs al trunk:
```
URI 1: sip:entrada@203.0.113.10:5060  Priority=10  Weight=10  (principal)
URI 2: sip:entrada@203.0.113.20:5060  Priority=20  Weight=10  (backup)
```

Twilio intentará la prioridad 10 primero; si falla, pasa a la 20.

### En pjsip.conf (Asterisk principal)

Sin cambios necesarios en el servidor principal para entrantes.
Para salientes, considerar un segundo endpoint en Asterisk con failover.

---

## Anexo D: Fail2ban para protección contra escaneo SIP

Protege Asterisk de intentos de fuerza bruta y escaneo SIP.

```bash
# Instalar
sudo apt install fail2ban

# Crear filtro SIP para Asterisk
sudo tee /etc/fail2ban/filter.d/asterisk.conf << 'EOF'
[Definition]
failregex = NOTICE.* .*: Registration from '.*' failed for '<HOST>.*' - Wrong password
            NOTICE.* .*: Registration from '.*' failed for '<HOST>.*' - No matching peer found
            NOTICE.* .*: Registration from '.*' failed for '<HOST>.*' - Username/auth name mismatch
            NOTICE.* <HOST> failed to authenticate as '.*'$
            NOTICE.* .*: No registration for peer '.*' \(from <HOST>\)
            NOTICE.* .*: Host <HOST> failed MD5 authentication for '.*'
            VERBOSE.* SIP/<HOST>-.*Received incoming SIP connection from unknown peer
ignoreregex =
EOF

# Crear jail para Asterisk
sudo tee /etc/fail2ban/jail.d/asterisk.conf << 'EOF'
[asterisk]
enabled  = true
port     = 5060,5061
protocol = udp
filter   = asterisk
logpath  = /var/log/asterisk/full
maxretry = 5
findtime = 21600
bantime  = 86400
EOF

sudo systemctl restart fail2ban
sudo fail2ban-client status asterisk
```

---

## Anexo E: Grabación de llamadas

Agregar grabación a llamadas entrantes y salientes:

```ini
; En extensions.conf, agregar MixMonitor en el dialplan:

; Grabación llamada entrante (en from-twilio-routing):
exten => YOUR_DID_1,1,NoOp(Grabando llamada entrante)
 same =>            n,MixMonitor(/var/spool/asterisk/recording-${STRFTIME(${EPOCH},,\%Y\%m\%d-\%H\%M\%S)}-in-${CALLERID(num)}.wav,b)
 same =>            n,Dial(PJSIP/1001,30,tr)
 same =>            n,Hangup()

; Grabación llamada saliente (en outbound-twilio):
exten => _+X.,1,NoOp(Grabando llamada saliente)
 same =>     n,MixMonitor(/var/spool/asterisk/recording-${STRFTIME(${EPOCH},,\%Y\%m\%d-\%H\%M\%S)}-out-${EXTEN}.wav,b)
 same =>     n,Set(CALLERID(all)=${OUTBOUND_CALLERID})
 same =>     n,Dial(PJSIP/${EXTEN}@twilio-trunk,60,tT)
 same =>     n,Hangup()
```

---

## Anexo F: Monitoring básico con scripts

```bash
# Script de monitoreo básico (agregar a cron cada 5 min)
#!/usr/bin/env bash
ASTERISK_UP=$(systemctl is-active asterisk 2>/dev/null)
if [[ "${ASTERISK_UP}" != "active" ]]; then
  echo "ALERTA: Asterisk no está corriendo" | mail -s "Asterisk Down" admin@miempresa.com
  systemctl start asterisk
fi
```

```bash
# Agregar al cron:
# sudo crontab -e
# */5 * * * * /usr/local/bin/asterisk-monitor.sh
```
