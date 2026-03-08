# 07. Troubleshooting

Tabla de errores comunes con causa, dónde mirar y cómo corregir.

## Errores SIP y red

| Síntoma | Causa probable | Dónde mirar | Cómo corregir |
|---------|----------------|-------------|---------------|
| **Could not create dialog to invalid URI** | Request-URI incorrecto; dominio de terminación mal configurado | pjsip.conf, outbound_proxy, nombre del endpoint | Verificar que el endpoint saliente tenga el nombre exacto de tu Termination URI. Verificar outbound_proxy con `\;lr`. |
| **401 Unauthorized** | Twilio rechaza por IP no autorizada | IP ACL en Twilio, IP pública de Asterisk | Agregar la IP pública de Asterisk a la IP ACL del trunk. Verificar con `curl ifconfig.me`. |
| **407 Proxy Authentication Required** | Twilio espera credenciales pero usas IP ACL | Configuración Twilio | Asegurarse de que la IP ACL esté asociada al trunk y que no haya Credential List activa si usas solo IP ACL. |
| **408 Request Timeout** | Twilio no recibe respuesta a tiempo | Firewall, NAT, red | Abrir 5060/UDP y RTP. Verificar que Asterisk pueda recibir y enviar. Revisar NAT (external_* en transport). |
| **504 Request Timeout** | Gateway Twilio no responde | Número destino, región | Verificar que el número sea válido. Probar con otro número. Revisar logs Twilio. |
| **415 Unsupported Media Type** | Codec no soportado | pjsip.conf allow= | Asegurar `allow=ulaw` y `allow=alaw`. No usar g729, g722 u otros sin verificar soporte Twilio. |
| **Llamada entra pero sin audio** | RTP bloqueado o NAT mal configurado | Firewall, rtp.conf, external_media_address | Abrir rango RTP en firewall. Si hay NAT, configurar external_media_address y local_net. |
| **Llamada dura ~30 seg y se cae** | Contact privado, ACK mal manejado | Via/Contact en SIP | Usar `force_rport=yes` y `rewrite_contact=yes` en endpoint. Verificar que no se manipulen headers Via/Contact. |
| **Llamada no llega a Asterisk** | Origination mal configurada, firewall | Twilio Origination URI, firewall | Verificar que la Origination apunte a IP o FQDN correctos y puerto 5060. Verificar que 5060/UDP esté abierto. |
| **Asterisk recibe INVITE pero no asocia al endpoint** | identify no hace match | pjsip show identifies, IP origen | Verificar que las IPs de Twilio en identify incluyan la región usada. Agregar rangos si falta. Revisar `pjsip set logger on` para ver IP de origen. |

## Comandos de diagnóstico

```bash
# Ver tráfico SIP (requiere sngrep o tcpdump)
sudo sngrep -d any port 5060

# Logs Asterisk
sudo tail -f /var/log/asterisk/messages

# Estado PJSIP
asterisk -rx "pjsip show endpoints"
asterisk -rx "pjsip show identifies"
```

## Referencias

- [Twilio SIP Trunking IP Addresses](https://www.twilio.com/docs/sip-trunking/ip-addresses)
- [Twilio Sending SIP Best Practices](https://www.twilio.com/docs/sip-trunking/sending-sip-to-twilio-best-practices)
- [Asterisk PJSIP Configuration](https://docs.asterisk.org/Configuration/Channel-Drivers/SIP/Configuring-res_pjsip/)
