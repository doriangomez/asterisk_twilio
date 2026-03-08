# Anexo: Credential List y Secure Trunking

Para escalar después de la versión inicial con IP ACL.

## Credential List (autenticación por usuario/contraseña)

En lugar de IP ACL, Twilio puede exigir usuario y contraseña.

### En Twilio

1. **Credential Lists** → Create new
2. Nombre: `asterisk-credentials`
3. Agregar credencial: username y password
4. En el trunk → **Termination** → Authentication → asociar Credential List

### En Asterisk pjsip.conf

Agregar auth al endpoint saliente:

```ini
[miempresa.pstn.twilio.com]
type=endpoint
; ... resto igual ...
auth=twilio-auth

[twilio-auth]
type=auth
auth_type=userpass
username=USUARIO_DE_TWILIO
password=PASSWORD_DE_TWILIO
```

## Secure Trunking (TLS + SRTP)

Para TLS en signaling y SRTP en media:

### En Twilio

1. Crear **Secure Trunk** en lugar de trunk normal
2. Twilio usará 5061/TLS para signaling
3. Media con SRTP

### En Asterisk

1. Crear transport TLS en pjsip.conf:

```ini
[transport-tls]
type=transport
protocol=tls
bind=0.0.0.0:5061
cert_file=/path/to/cert.pem
priv_key_file=/path/to/key.pem
```

2. Actualizar endpoint para usar `transport=transport-tls`
3. Configurar `media_encryption=sdes` o `media_encryption=dtls` según Twilio

### Firewall

- 5061/TCP (TLS) en lugar de o además de 5060/UDP

## Orden recomendado de migración

1. IP ACL (actual) → validar todo
2. Credential List → si necesitas IPs dinámicas
3. Secure Trunking → si requieres cifrado
