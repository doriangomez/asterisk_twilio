# Troncal SIP Twilio ↔ Asterisk PJSIP

Configuración completa de troncal SIP entre **Twilio Elastic SIP Trunking** y **Asterisk puro** usando PJSIP, para llamadas salientes y entrantes, con enfoque de producción.

## Arquitectura

```
SALIENTE: Extensión SIP → Asterisk → Twilio (Termination) → PSTN
ENTRANTE: PSTN → Twilio → Asterisk (Origination) → Extensión SIP
```

- **Asterisk**: PJSIP (no chan_sip)
- **Autenticación saliente**: IP ACL en Twilio
- **Validación entrante**: PJSIP identify por IPs oficiales Twilio
- **Codecs**: PCMU (G.711 μ-law) y PCMA (G.711 A-law)

## Estructura del proyecto

```
.
├── README.md
├── docs/
│   ├── 01-arquitectura.md
│   ├── 02-prerequisitos.md
│   ├── 03-twilio-setup.md
│   ├── 04-asterisk-setup.md
│   ├── 05-firewall.md
│   ├── 06-validacion.md
│   ├── 07-troubleshooting.md
│   ├── 08-rollback.md
│   └── 09-checklist-produccion.md
├── asterisk/
│   ├── pjsip.conf
│   ├── rtp.conf
│   └── extensions.conf
├── scripts/
│   └── validacion.sh
├── vars.ejemplo
└── anexo/
    └── credential-list-secure-trunk.md
```

## Inicio rápido

1. **Validar prerequisitos**: `docs/02-prerequisitos.md`
2. **Configurar Twilio**: `docs/03-twilio-setup.md`
3. **Configurar Asterisk**: `docs/04-asterisk-setup.md`
4. **Abrir firewall**: `docs/05-firewall.md`
5. **Validar**: `bash scripts/validacion.sh`

## Documentación completa

| Documento | Contenido |
|-----------|-----------|
| [01-arquitectura](docs/01-arquitectura.md) | Diseño general, flujos, componentes |
| [02-prerequisitos](docs/02-prerequisitos.md) | Validaciones previas, supuestos |
| [03-twilio-setup](docs/03-twilio-setup.md) | Pasos exactos en Twilio Console |
| [04-asterisk-setup](docs/04-asterisk-setup.md) | Instalación y configuración Asterisk |
| [05-firewall](docs/05-firewall.md) | Reglas de firewall |
| [06-validacion](docs/06-validacion.md) | Comandos y plan de pruebas |
| [07-troubleshooting](docs/07-troubleshooting.md) | Errores comunes y soluciones |
| [08-rollback](docs/08-rollback.md) | Plan de rollback |
| [09-checklist-produccion](docs/09-checklist-produccion.md) | Checklist final |

## Variables a personalizar

Antes de aplicar, reemplaza en los archivos:

| Variable | Descripción | Ejemplo |
|----------|-------------|---------|
| `TU_IP_PUBLICA` | IP pública del servidor Asterisk | `203.0.113.50` |
| `TU_FQDN` | FQDN público (si aplica) | `asterisk.midominio.com` |
| `TU_TRUNK_SID` | Trunk SID de Twilio | `TRxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx` |
| `TU_TERMINATION_URI` | Dominio de terminación Twilio | `midominio-trunk.pstn.twilio.com` |
| `TU_DID` | Número DID comprado en Twilio | `+573001234567` |
| `TU_PAIS` | País para marcación saliente | `CO` (Colombia) |

## Licencia

Uso interno / documentación técnica.
