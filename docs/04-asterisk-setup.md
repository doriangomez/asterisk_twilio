# 04. Configuración en Asterisk

Pasos exactos para instalar y configurar Asterisk con PJSIP.

## A. Instalación (Debian/Ubuntu)

```bash
sudo apt update
sudo apt install -y asterisk
```

Verificar versión:

```bash
asterisk -V
```

## B. Backup de archivos existentes

```bash
sudo cp /etc/asterisk/pjsip.conf /etc/asterisk/pjsip.conf.bak.$(date +%Y%m%d)
sudo cp /etc/asterisk/rtp.conf /etc/asterisk/rtp.conf.bak.$(date +%Y%m%d)
sudo cp /etc/asterisk/extensions.conf /etc/asterisk/extensions.conf.bak.$(date +%Y%m%d)
```

## C. Personalizar variables

Antes de copiar, reemplaza en los archivos:

| Archivo | Buscar | Reemplazar por |
|---------|--------|----------------|
| pjsip.conf | `miempresa.pstn.twilio.com` | Tu Termination URI (ej: `miempresa-asterisk.pstn.twilio.com`) |
| pjsip.conf | NAT (opcional) | Descomentar y poner `TU_IP_PUBLICA`, `local_net` |
| extensions.conf | `+573001234567` | Tu DID real |
| extensions.conf | `miempresa.pstn.twilio.com` | Tu Termination URI (mismo que pjsip.conf) |

## D. Copiar archivos

```bash
sudo cp asterisk/pjsip.conf /etc/asterisk/
sudo cp asterisk/rtp.conf /etc/asterisk/
sudo cp asterisk/extensions.conf /etc/asterisk/
```

## E. Configurar NAT (si Asterisk está detrás de NAT)

Editar `/etc/asterisk/pjsip.conf`, sección `[transport-udp]`:

```ini
[transport-udp]
type=transport
protocol=udp
bind=0.0.0.0:5060
external_signaling_address=TU_IP_PUBLICA
external_media_address=TU_IP_PUBLICA
local_net=192.168.1.0/24
```

Reemplazar `TU_IP_PUBLICA` y `192.168.1.0/24` por tus valores.

## F. Permisos

```bash
sudo chown asterisk:asterisk /etc/asterisk/pjsip.conf
sudo chown asterisk:asterisk /etc/asterisk/rtp.conf
sudo chown asterisk:asterisk /etc/asterisk/extensions.conf
```

## G. Recargar configuración

```bash
sudo asterisk -rx "core reload"
# o
sudo systemctl restart asterisk
```

## H. pjsip_wizard.conf – ¿usar o no?

**No se usa en esta implementación.** Razones:

| Aspecto | pjsip.conf tradicional | pjsip_wizard.conf |
|---------|-------------------------|-------------------|
| Legibilidad | Alta, explícito | Más compacto, menos visible |
| Mantenimiento | Fácil, un archivo | Wizard genera objetos dinámicamente |
| Debug | Objetos visibles con `pjsip show` | Mismo |
| Trunking Twilio | Funciona igual | Funciona igual |

**Recomendación**: Mantener `pjsip.conf` tradicional para claridad y control. El wizard es útil cuando hay muchos endpoints similares (ej: muchos trunks con la misma plantilla).

## I. Explicación de archivos

### pjsip.conf

| Sección | Propósito |
|---------|-----------|
| `[transport-udp]` | Transport SIP UDP 5060, opcional NAT |
| `[twilio-aor]` | AOR para trunk (contact vacío = sin registro) |
| `[twilio]` | Endpoint entrante; identify lo asocia por IP |
| `[miempresa.pstn.twilio.com]` | Endpoint saliente; Request-URI = sip:+num@dominio |
| `[twilio-identify*]` | Match de IPs Twilio al endpoint twilio |
| `[1001]`, `[1001-auth]`, `[1001-aor]` | Extensión de prueba |

### rtp.conf

| Parámetro | Valor | Uso |
|-----------|-------|-----|
| rtpstart | 10000 | Inicio del rango RTP |
| rtpend | 20000 | Fin del rango RTP |

### extensions.conf

| Contexto | Uso |
|----------|-----|
| `interno` | Extensiones locales, prefijo 9 para PSTN |
| `from-twilio` | Llamadas entrantes desde Twilio |
| `outbound-twilio` | Normalización E.164 y envío al trunk |
