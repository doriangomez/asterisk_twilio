# 09. Checklist final – Salida a producción

## Pre-despliegue

- [ ] IP pública del servidor Asterisk documentada
- [ ] NAT configurado (external_* y local_net) si aplica
- [ ] Puertos 5060/UDP y RTP abiertos en firewall
- [ ] Twilio: Trunk creado, Trunk SID anotado
- [ ] Twilio: Termination URI configurada, IP ACL con IP de Asterisk
- [ ] Twilio: Origination URI apuntando a IP o FQDN de Asterisk
- [ ] Twilio: DID asociado al trunk
- [ ] pjsip.conf: Termination URI en nombre de endpoint y outbound_proxy
- [ ] pjsip.conf: identify con IPs Twilio (regiones necesarias)
- [ ] extensions.conf: DID y Termination URI reemplazados
- [ ] extensions.conf: Caller ID = número verificado/comprado
- [ ] Backup de archivos originales creado

## Post-despliegue

- [ ] `pjsip show transports` OK
- [ ] `pjsip show endpoints` OK
- [ ] `pjsip show identifies` OK
- [ ] Llamada saliente: conecta, audio OK
- [ ] Llamada entrante: conecta, audio OK
- [ ] Caller ID saliente correcto
- [ ] Codec ulaw o alaw negociado

## Opcional (escalado futuro)

- [ ] TLS/SRTP
- [ ] Múltiples rutas de Origination
- [ ] Varios DIDs con ruteo por número
- [ ] Colas, ring groups, horarios
- [ ] Grabación
- [ ] Failover
