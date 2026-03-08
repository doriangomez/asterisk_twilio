# 01. Arquitectura

## Diseño general

```
┌─────────────────┐     SIP/RTP      ┌─────────────────┐     PSTN      ┌─────────┐
│   Asterisk      │ ◄──────────────► │     Twilio       │ ◄───────────► │  PSTN   │
│   (PJSIP)       │   Origination    │ Elastic SIP      │  Termination  │ (cel,   │
│                 │   Termination    │ Trunk            │               │  fijo)  │
└────────┬────────┘                  └─────────────────┘               └─────────┘
         │
         │ SIP (registro interno)
         ▼
┌─────────────────┐
│  Extensiones    │
│  (1001, etc.)   │
└─────────────────┘
```

## Flujos

### Llamada saliente

1. Extensión 1001 marca `9` + número externo (ej: `93001234567`)
2. Asterisk recibe en contexto `interno`, aplica prefijo `outbound-twilio`
3. Asterisk envía INVITE a `sip:+573001234567@TU_TERMINATION_URI` (dominio `.pstn.twilio.com`)
4. Twilio valida IP origen contra IP ACL
5. Twilio entrega a PSTN
6. RTP bidireccional: Asterisk ↔ Twilio ↔ PSTN

### Llamada entrante

1. Llamada llega al DID de Twilio (ej: `+573001234567`)
2. Twilio envía INVITE a Origination SIP URI: `sip:entrada@TU_FQDN:5060`
3. Asterisk recibe en contexto `from-twilio`
4. PJSIP identifica el origen por `identify` (IPs Twilio)
5. Asterisk enruta a extensión 1001 (o ring group)
6. RTP bidireccional

## Componentes

| Componente | Rol |
|------------|-----|
| **Twilio Termination** | Recibe tráfico SIP saliente desde Asterisk hacia PSTN |
| **Twilio Origination** | Envía tráfico SIP entrante desde PSTN hacia Asterisk |
| **IP ACL** | Autentica llamadas salientes por IP (sin usuario/contraseña) |
| **PJSIP identify** | Asocia INVITEs entrantes al endpoint Twilio por IP origen |
| **Transport UDP** | SIP sobre UDP 5060 (sin TLS en primera versión) |

## Trunking puro (no registro)

- **No** se registra la trunk en Twilio como un softphone
- Asterisk **envía** INVITEs salientes al dominio de terminación
- Twilio **envía** INVITEs entrantes a la Origination URI
- No hay REGISTER entre Asterisk y Twilio

## Codecs

- **PCMU** (G.711 μ-law): obligatorio para compatibilidad Twilio
- **PCMA** (G.711 A-law): soportado por Twilio
- Otros codecs pueden causar `415 Unsupported Media Type`
