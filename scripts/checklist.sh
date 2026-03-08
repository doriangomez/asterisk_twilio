#!/usr/bin/env bash
# =============================================================================
# checklist.sh — Checklist de salida a producción
# =============================================================================
# Uso: sudo bash scripts/checklist.sh
# Imprime un checklist interactivo para validar antes de salir a producción.
# =============================================================================

echo ""
echo "╔══════════════════════════════════════════════════════════════════╗"
echo "║   CHECKLIST DE SALIDA A PRODUCCIÓN — Twilio + Asterisk PJSIP    ║"
echo "╚══════════════════════════════════════════════════════════════════╝"
echo ""

cat << 'CHECKLIST'
TWILIO (hacer en consola de Twilio)
────────────────────────────────────
[ ] 1. Elastic SIP Trunk creado con nombre descriptivo
[ ] 2. Termination SIP URI configurada (miempresa-trunk.pstn.twilio.com)
[ ] 3. IP Access Control List creada con la IP pública del servidor Asterisk
[ ] 4. IP ACL asociada al trunk de terminación
[ ] 5. Origination SIP URI configurada apuntando a la IP/FQDN de Asterisk
[ ] 6. DID comprado y asociado al trunk
[ ] 7. Caller ID verificado/comprado para llamadas salientes
[ ] 8. Trunk habilitado (activo/enabled)

SERVIDOR ASTERISK (Linux)
─────────────────────────
[ ] 9.  Asterisk 20 LTS instalado y corriendo (systemctl status asterisk)
[ ] 10. pjsip.conf copiado a /etc/asterisk/pjsip.conf
[ ] 11. rtp.conf copiado a /etc/asterisk/rtp.conf
[ ] 12. extensions.conf copiado a /etc/asterisk/extensions.conf
[ ] 13. Todas las variables reemplazadas (YOUR_PUBLIC_IP, YOUR_TRUNK_DOMAIN, etc.)
[ ] 14. external_signaling_address = IP pública real del servidor
[ ] 15. external_media_address = IP pública real del servidor
[ ] 16. local_net = CIDR correcto de la LAN
[ ] 17. outbound_proxy = sip:YOUR_TRUNK_DOMAIN;lr (dominio de terminación Twilio)
[ ] 18. Contraseñas de extensiones internas cambiadas (no dejar defaults)

FIREWALL
────────
[ ] 19. Puerto 5060/UDP abierto para IPs de señalización Twilio
[ ] 20. Puertos 10000-20000/UDP abiertos para RTP
[ ] 21. Puerto 22/TCP abierto para SSH (solo tu IP de admin)
[ ] 22. Firewall del proveedor cloud revisado (AWS Security Groups, GCP Firewall, etc.)
[ ] 23. No hay iptables/nftables residual que bloquee tráfico

RED Y NAT
─────────
[ ] 24. IP pública del servidor correctamente detectada
[ ] 25. NAT configurado correctamente en pjsip.conf si aplica
[ ] 26. DNS del dominio .pstn.twilio.com resuelve correctamente
[ ] 27. No hay NAT simétrico o CGNAT que bloquee el RTP bidireccional
[ ] 28. rtpkeepalive=30 activo en rtp.conf para mantener pinholes NAT

PRUEBAS FUNCIONALES
───────────────────
[ ] 29. Extensión interna 1001 registrada en Asterisk (pjsip show endpoints)
[ ] 30. Prueba de eco interno (*43) funciona desde extensión interna
[ ] 31. Llamada saliente a celular completada con audio bidireccional
[ ] 32. CallerID correcto en llamada saliente
[ ] 33. Llamada entrante desde PSTN al DID llegó a extensión 1001
[ ] 34. CallerID del llamante visible en la extensión destino
[ ] 35. Audio correcto en ambos sentidos en llamada entrante
[ ] 36. DTMF funciona en ambas direcciones
[ ] 37. Codec negociado es PCMU o PCMA (no otros)
[ ] 38. Llamadas de más de 1 minuto no se caen (sin problema de re-INVITE)

MONITOREO Y LOGS
────────────────
[ ] 39. /var/log/asterisk/full sin errores críticos
[ ] 40. logrotate configurado para los logs de Asterisk
[ ] 41. Proceso asterisk supervisado (systemd con Restart=on-failure)
[ ] 42. Alertas básicas configuradas (fail2ban para SIP brute-force)

SEGURIDAD
─────────
[ ] 43. Contraseñas fuertes en todas las extensiones SIP
[ ] 44. fail2ban instalado y configurando bloqueo de IPs atacantes
[ ] 45. No hay contextos con acceso irrestricto a PSTN desde cualquier origen
[ ] 46. context "from-twilio" NO incluido en endpoint de extensiones internas
[ ] 47. No hay extensiones con contexto "default" irrestricto

DOCUMENTACIÓN
─────────────
[ ] 48. IP pública, dominio del trunk, DIDs documentados internamente
[ ] 49. Credenciales guardadas en gestor de contraseñas (no en texto plano)
[ ] 50. Plan de rollback documentado y probado (scripts/backup.sh)

╔══════════════════════════════════════════════════════════════════╗
║  Si todos los ítems están marcados [✓], el sistema está listo   ║
║  para producción.                                                ║
╚══════════════════════════════════════════════════════════════════╝
CHECKLIST

echo ""
echo "Comandos rápidos de verificación final:"
echo ""
echo "  asterisk -rx 'pjsip show endpoints'"
echo "  asterisk -rx 'pjsip show transports'"
echo "  asterisk -rx 'pjsip show identifies'"
echo "  asterisk -rx 'core show channels'"
echo "  tail -50 /var/log/asterisk/full"
echo "  ss -ulnp | grep asterisk"
echo "  curl -s ifconfig.me  # Verificar IP pública"
echo ""
