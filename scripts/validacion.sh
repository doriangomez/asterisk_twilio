#!/bin/bash
# =============================================================================
# validacion.sh - Script de validación para troncal Twilio-Asterisk
# =============================================================================
# Ejecutar como root o con sudo para comandos que lo requieran.
# =============================================================================

echo "=== Validación Troncal Twilio-Asterisk ==="
echo

# 1. Asterisk
echo "1. Asterisk instalado y versión:"
if command -v asterisk &>/dev/null; then
    asterisk -V
else
    echo "   ADVERTENCIA: asterisk no encontrado (instalar en el servidor)"
fi
echo

# 2. Módulos PJSIP
echo "2. Módulos PJSIP:"
if command -v asterisk &>/dev/null; then
    asterisk -rx "module show like pjsip" 2>/dev/null | head -5 || echo "   (Asterisk no corriendo o sin módulos)"
else
    echo "   (asterisk no instalado)"
fi
echo

# 3. Transports
echo "3. Transports PJSIP:"
if command -v asterisk &>/dev/null; then
    asterisk -rx "pjsip show transports" 2>/dev/null || echo "   (Ejecutar con Asterisk corriendo)"
else
    echo "   (asterisk no instalado)"
fi
echo

# 4. Endpoints
echo "4. Endpoints PJSIP:"
if command -v asterisk &>/dev/null; then
    asterisk -rx "pjsip show endpoints" 2>/dev/null || echo "   (Ejecutar con Asterisk corriendo)"
else
    echo "   (asterisk no instalado)"
fi
echo

# 5. Identifies
echo "5. Identifies PJSIP:"
if command -v asterisk &>/dev/null; then
    asterisk -rx "pjsip show identifies" 2>/dev/null || echo "   (Ejecutar con Asterisk corriendo)"
else
    echo "   (asterisk no instalado)"
fi
echo

# 6. Puertos
echo "6. Puertos SIP/RTP en escucha:"
ss -ulnp 2>/dev/null | grep -E "5060|10000" || echo "   (ss no disponible o puertos no abiertos)"
echo

# 7. IP pública
echo "7. IP pública (para Twilio IP ACL):"
curl -s --max-time 5 ifconfig.me 2>/dev/null || echo "   (curl no disponible o sin conexión)"
echo

echo "=== Fin validación ==="
