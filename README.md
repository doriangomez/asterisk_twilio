# Twilio Elastic SIP Trunk + Asterisk PJSIP

Configuración completa y lista para producción de una troncal SIP entre **Twilio Elastic SIP Trunking** y **Asterisk puro con PJSIP**, sin FreePBX ni GUI de terceros.

## Qué incluye

```
.
├── asterisk-conf/
│   ├── pjsip.conf          # Troncal Twilio + extensiones internas PJSIP
│   ├── extensions.conf      # Dialplan: interno, saliente, entrante
│   └── rtp.conf             # Rango de puertos RTP
├── scripts/
│   ├── firewall-setup.sh    # Reglas de firewall (ufw/iptables/firewalld)
│   ├── pre-flight-check.sh  # Verificación de prerrequisitos
│   └── validate-asterisk.sh # Validación post-configuración
└── docs/
    └── GUIA-COMPLETA.md     # Guía paso a paso con troubleshooting
```

## Arquitectura

```
Saliente:  [Softphone] → [Asterisk PJSIP] → [Twilio Termination] → PSTN
Entrante:  PSTN → [Twilio Origination] → [Asterisk PJSIP] → [Softphone]
```

| Característica | Valor |
|---|---|
| Channel driver | PJSIP (no chan_sip) |
| Auth saliente | IP ACL en Twilio |
| Auth entrante | identify/match por IPs oficiales Twilio |
| Codecs | PCMU (G.711 μ-law), PCMA (G.711 A-law) |
| Transporte | UDP 5060 |
| RTP | UDP 10000-20000 |
| Registro SIP | No (trunking puro) |
| NAT | Soportado (external_signaling/media_address) |

## Inicio rápido

```bash
# 1. Verificar prerrequisitos
sudo bash scripts/pre-flight-check.sh

# 2. Backup de configuración existente
sudo mkdir -p /etc/asterisk/backup-$(date +%Y%m%d)
sudo cp /etc/asterisk/pjsip.conf /etc/asterisk/backup-$(date +%Y%m%d)/ 2>/dev/null
sudo cp /etc/asterisk/extensions.conf /etc/asterisk/backup-$(date +%Y%m%d)/ 2>/dev/null

# 3. Copiar archivos
sudo cp asterisk-conf/*.conf /etc/asterisk/
sudo chown asterisk:asterisk /etc/asterisk/{pjsip,extensions,rtp}.conf

# 4. Personalizar (reemplazar placeholders TU_*)
sudo nano /etc/asterisk/pjsip.conf
sudo nano /etc/asterisk/extensions.conf

# 5. Configurar firewall
sudo bash scripts/firewall-setup.sh

# 6. Recargar Asterisk
sudo asterisk -rx "core reload"

# 7. Validar
sudo bash scripts/validate-asterisk.sh
```

## Pasos en Twilio Console

1. Crear Elastic SIP Trunk
2. Configurar Termination URI (`mi-empresa.pstn.twilio.com`)
3. Agregar IP pública del servidor a la IP ACL
4. Configurar Origination URI (`sip:entrada@TU_IP:5060`)
5. Asociar número DID al trunk

Detalle completo en [docs/GUIA-COMPLETA.md](docs/GUIA-COMPLETA.md).

## Placeholders a reemplazar

| Placeholder | Descripción | Ejemplo |
|---|---|---|
| `TU_IP_PUBLICA` | IP pública del servidor Asterisk | `203.0.113.50` |
| `TU_TRUNK_TERMINATION_DOMAIN` | Subdominio del trunk Twilio | `mi-empresa` |
| Contraseñas extensiones | Contraseñas seguras | `S3gur@P4ss!` |
| `+573001234567` | Tu número DID Twilio | `+573001234567` |

## Documentación

- [Guía completa de configuración](docs/GUIA-COMPLETA.md) — incluye arquitectura, pasos Twilio, pasos Asterisk, firewall, pruebas, troubleshooting, rollback y checklist de producción.
- [Twilio IP Addresses](https://www.twilio.com/docs/sip-trunking/ip-addresses) — IPs oficiales de señalización y media.
- [Twilio SIP Trunk Troubleshooting](https://www.twilio.com/docs/sip-trunking/troubleshooting) — guía oficial de diagnóstico.
