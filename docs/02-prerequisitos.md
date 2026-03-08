# 02. Prerequisitos y validaciones previas

Antes de aplicar cualquier cambio, valida y documenta lo siguiente.

## Checklist de validación

### 1. Servidor Asterisk

| Item | Cómo validar | Valor esperado |
|------|--------------|----------------|
| IP pública | `curl -s ifconfig.me` o ver en panel cloud | `TU_IP_PUBLICA` |
| Detrás de NAT | ¿Hay router/firewall entre Asterisk e internet? | Sí/No |
| Versión Asterisk | `asterisk -V` | 16+ recomendado (18, 19, 20) |
| Sistema operativo | `cat /etc/os-release` | Debian 11/12, Ubuntu 20.04/22.04, RHEL 8/9 |
| PJSIP cargado | `asterisk -rx "module show like pjsip"` | pjsip.so, res_pjsip.so, etc. |

### 2. Red y firewall

| Item | Cómo validar | Valor esperado |
|------|--------------|----------------|
| SIP 5060/UDP | `ss -ulnp \| grep 5060` o `netstat` | Asterisk escuchando |
| RTP (ej. 10000-20000) | Ver `rtp.conf` | Rango definido y abierto |
| Firewall local | `ufw status` o `firewall-cmd --list-all` | Reglas documentadas |
| Proveedor cloud | Security groups / ACLs | Puertos SIP y RTP permitidos |

### 3. Twilio

| Item | Cómo validar | Valor esperado |
|------|--------------|----------------|
| Cuenta Twilio | Console activa | Cuenta verificada |
| DID comprado | Console → Phone Numbers | Número E.164 (ej: +573001234567) |
| Elastic SIP Trunking | Producto habilitado | Acceso a SIP Trunking |

### 4. Parámetros de operación

| Item | Valor a definir |
|------|-----------------|
| FQDN público (si aplica) | `asterisk.midominio.com` |
| Extensión de prueba | `1001` |
| País marcación saliente | `CO` (Colombia) |
| Caller ID saliente | Debe ser número verificado/comprado en Twilio |
| TLS/SRTP | Primera versión: No (UDP/RTP simple) |

## Comandos de validación rápida

```bash
# IP pública
curl -s ifconfig.me

# Asterisk y PJSIP
asterisk -V
asterisk -rx "module show like pjsip"

# Puertos
ss -ulnp | grep -E "5060|10000"

# Firewall (Debian/Ubuntu)
sudo ufw status numbered
```

## Documentar antes de empezar

Crea un archivo `vars.env` (no versionar) con tus valores:

```bash
# vars.env - NO SUBIR A GIT
export TU_IP_PUBLICA="203.0.113.50"
export TU_FQDN="asterisk.midominio.com"
export TU_TRUNK_SID="TRxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
export TU_TERMINATION_URI="midominio-trunk.pstn.twilio.com"
export TU_DID="+573001234567"
export TU_PAIS="CO"
```
