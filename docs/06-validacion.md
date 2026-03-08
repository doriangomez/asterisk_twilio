# 06. Validación y pruebas

## Comandos en Asterisk CLI

Conectar a la consola:

```bash
sudo asterisk -rvvv
```

### Verificación de configuración

```
pjsip show transports
pjsip show endpoints
pjsip show aors
pjsip show identifies
```

### Logging para debug

```
pjsip set logger on
core set verbose 5
core set debug 5
```

Para apagar:

```
core set verbose 0
core set debug 0
```

## Pruebas funcionales

### Llamada saliente

1. Registrar un softphone en extensión 1001 (usuario 1001, contraseña de pjsip.conf)
2. Marcar `93001234567` (o el número de prueba)
3. Verificar: llamada sale, hay audio bidireccional, caller ID correcto

### Llamada entrante

1. Llamar al DID de Twilio desde un celular
2. Verificar: Asterisk recibe, suena 1001, hay audio bidireccional

### Validaciones adicionales

| Item | Cómo validar |
|------|--------------|
| Codec negociado | `asterisk -rx "core show channels"` durante la llamada |
| Caller ID | Ver en pantalla del celular |
| DTMF | Si aplica, probar menús IVR |

## Pruebas de red

```bash
# Puertos abiertos
ss -ulnp | grep -E "5060|10000"

# Resolución DNS del dominio de terminación
dig miempresa.pstn.twilio.com +short

# Conectividad (desde el servidor)
nc -vzu miempresa.pstn.twilio.com 5060
```

## Plan de pruebas resumido

| # | Prueba | Resultado esperado |
|---|--------|-------------------|
| 1 | pjsip show endpoints | twilio y miempresa.pstn.twilio.com visibles |
| 2 | pjsip show identifies | Múltiples identify para twilio |
| 3 | Llamada saliente 9+numero | Llamada conecta, audio OK |
| 4 | Llamada entrante al DID | Llamada conecta, audio OK |
| 5 | Caller ID saliente | Número DID en pantalla destino |
| 6 | Codec | ulaw o alaw |
