#!/bin/bash
# =============================================================================
# validate-asterisk.sh — Validación completa de la configuración Asterisk+Twilio
# =============================================================================
# Ejecuta todas las pruebas de validación para confirmar que la troncal
# Twilio Elastic SIP Trunk está correctamente configurada.
#
# EJECUTAR: sudo bash validate-asterisk.sh
# =============================================================================

set -uo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

PASS=0
FAIL=0
WARN=0

pass()  { ((PASS++)); echo -e "${GREEN}[PASS]${NC} $1"; }
fail()  { ((FAIL++)); echo -e "${RED}[FAIL]${NC} $1"; }
warn()  { ((WARN++)); echo -e "${YELLOW}[WARN]${NC} $1"; }
info()  { echo -e "${BLUE}[INFO]${NC} $1"; }
section() { echo -e "\n${BLUE}=== $1 ===${NC}"; }

echo "============================================="
echo " Validación Asterisk + Twilio SIP Trunk"
echo " $(date)"
echo "============================================="

# -------------------------------------------------------
section "1. SISTEMA OPERATIVO Y ASTERISK"
# -------------------------------------------------------

# Verificar que Asterisk está instalado
if command -v asterisk &>/dev/null; then
    VER=$(asterisk -V 2>/dev/null)
    pass "Asterisk instalado: $VER"
else
    fail "Asterisk no está instalado"
fi

# Verificar que Asterisk está corriendo
if systemctl is-active --quiet asterisk 2>/dev/null || pgrep -x asterisk &>/dev/null; then
    pass "Asterisk está corriendo"
else
    fail "Asterisk no está corriendo (systemctl start asterisk)"
fi

# Verificar PJSIP cargado
if asterisk -rx "module show like res_pjsip" 2>/dev/null | grep -q "res_pjsip.so"; then
    pass "Módulo res_pjsip cargado"
else
    fail "Módulo res_pjsip NO cargado"
fi

# OS info
info "OS: $(cat /etc/os-release 2>/dev/null | grep PRETTY_NAME | cut -d= -f2 | tr -d '"')"
info "Kernel: $(uname -r)"

# -------------------------------------------------------
section "2. PJSIP — TRANSPORTE"
# -------------------------------------------------------

TRANSPORT_OUT=$(asterisk -rx "pjsip show transports" 2>/dev/null)
if echo "$TRANSPORT_OUT" | grep -q "transport-udp"; then
    pass "Transport UDP configurado"
    echo "$TRANSPORT_OUT" | head -20
else
    fail "Transport UDP no encontrado"
fi

# -------------------------------------------------------
section "3. PJSIP — ENDPOINTS"
# -------------------------------------------------------

ENDPOINTS_OUT=$(asterisk -rx "pjsip show endpoints" 2>/dev/null)
if echo "$ENDPOINTS_OUT" | grep -q "twilio-trunk"; then
    pass "Endpoint twilio-trunk configurado"
else
    fail "Endpoint twilio-trunk NO encontrado"
fi

if echo "$ENDPOINTS_OUT" | grep -q "1001"; then
    pass "Endpoint 1001 configurado"
else
    warn "Endpoint 1001 no encontrado (extensión de prueba)"
fi

echo "$ENDPOINTS_OUT" | head -30

# -------------------------------------------------------
section "4. PJSIP — AORs"
# -------------------------------------------------------

AORS_OUT=$(asterisk -rx "pjsip show aors" 2>/dev/null)
if echo "$AORS_OUT" | grep -q "twilio-trunk"; then
    pass "AOR twilio-trunk configurado"
else
    fail "AOR twilio-trunk NO encontrado"
fi
echo "$AORS_OUT" | head -20

# -------------------------------------------------------
section "5. PJSIP — IDENTIFY"
# -------------------------------------------------------

IDENTIFY_OUT=$(asterisk -rx "pjsip show identifies" 2>/dev/null)
if echo "$IDENTIFY_OUT" | grep -q "twilio-trunk-identify"; then
    pass "Identify twilio-trunk-identify configurado"
else
    fail "Identify para Twilio NO configurado — llamadas entrantes no se asociarán al endpoint"
fi

# -------------------------------------------------------
section "6. QUALIFY / CONECTIVIDAD TRUNK"
# -------------------------------------------------------

# Verificar que el AOR tiene contacto y qualify status
QUALIFY_OUT=$(asterisk -rx "pjsip show aor twilio-trunk" 2>/dev/null)
if echo "$QUALIFY_OUT" | grep -qiE "(avail|reachable)"; then
    pass "Trunk Twilio REACHABLE (qualify OK)"
elif echo "$QUALIFY_OUT" | grep -qiE "unavail"; then
    fail "Trunk Twilio UNAVAILABLE — verificar DNS, firewall, IP ACL en Twilio"
else
    warn "No se pudo determinar qualify status del trunk"
fi

# -------------------------------------------------------
section "7. RED — PUERTOS"
# -------------------------------------------------------

# SIP 5060
if ss -ulnp 2>/dev/null | grep -q ":5060"; then
    pass "Puerto SIP 5060/UDP abierto y escuchando"
else
    fail "Puerto SIP 5060/UDP NO escuchando"
fi

# RTP range
info "Rango RTP configurado: $(grep -E 'rtpstart|rtpend' /etc/asterisk/rtp.conf 2>/dev/null | tr '\n' ' ')"

# -------------------------------------------------------
section "8. RED — DNS"
# -------------------------------------------------------

# Resolver dominio Twilio
TWILIO_DOMAIN=$(grep "TWILIO_TERM_DOMAIN" /etc/asterisk/extensions.conf 2>/dev/null | head -1 | cut -d= -f2 | xargs)
if [ -n "$TWILIO_DOMAIN" ] && [ "$TWILIO_DOMAIN" != "TU_TRUNK_TERMINATION_DOMAIN.pstn.twilio.com" ]; then
    DNS_RESULT=$(dig +short "$TWILIO_DOMAIN" 2>/dev/null)
    if [ -n "$DNS_RESULT" ]; then
        pass "DNS resuelve $TWILIO_DOMAIN -> $DNS_RESULT"
    else
        fail "DNS NO resuelve $TWILIO_DOMAIN"
    fi
else
    warn "Dominio de terminación aún no configurado (TU_TRUNK_TERMINATION_DOMAIN)"
fi

# -------------------------------------------------------
section "9. RED — CONECTIVIDAD A TWILIO"
# -------------------------------------------------------

# Probar conectividad SIP a gateway Virginia
if command -v nc &>/dev/null; then
    if nc -z -w 3 -u 54.172.60.0 5060 2>/dev/null; then
        pass "Conectividad UDP a Twilio Virginia (54.172.60.0:5060)"
    else
        warn "No se pudo verificar conectividad UDP a Twilio (nc puede no funcionar con UDP)"
    fi
fi

# Probar con SIP OPTIONS si sipsak está disponible
if command -v sipsak &>/dev/null && [ -n "$TWILIO_DOMAIN" ] && [ "$TWILIO_DOMAIN" != "TU_TRUNK_TERMINATION_DOMAIN.pstn.twilio.com" ]; then
    if sipsak -vv -s "sip:test@${TWILIO_DOMAIN}" 2>/dev/null | grep -q "200"; then
        pass "SIP OPTIONS exitoso hacia $TWILIO_DOMAIN"
    else
        warn "SIP OPTIONS no respondió 200 (puede estar bloqueado o no configurado)"
    fi
fi

# -------------------------------------------------------
section "10. NAT / IP PÚBLICA"
# -------------------------------------------------------

PUBLIC_IP=$(curl -s -4 ifconfig.me 2>/dev/null || curl -s -4 icanhazip.com 2>/dev/null)
if [ -n "$PUBLIC_IP" ]; then
    info "IP pública detectada: $PUBLIC_IP"

    # Verificar si está configurada en pjsip.conf
    if grep -q "$PUBLIC_IP" /etc/asterisk/pjsip.conf 2>/dev/null; then
        pass "IP pública configurada en pjsip.conf (external_signaling_address)"
    else
        warn "IP pública $PUBLIC_IP NO aparece en pjsip.conf — si estás detrás de NAT, configúrala"
    fi
else
    warn "No se pudo detectar IP pública"
fi

# -------------------------------------------------------
section "11. DIALPLAN"
# -------------------------------------------------------

DIALPLAN_OUT=$(asterisk -rx "dialplan show from-twilio" 2>/dev/null)
if echo "$DIALPLAN_OUT" | grep -q "from-twilio"; then
    pass "Contexto from-twilio existe en el dialplan"
else
    fail "Contexto from-twilio NO existe"
fi

DIALPLAN_OUT2=$(asterisk -rx "dialplan show internal" 2>/dev/null)
if echo "$DIALPLAN_OUT2" | grep -q "internal"; then
    pass "Contexto internal existe en el dialplan"
else
    fail "Contexto internal NO existe"
fi

DIALPLAN_OUT3=$(asterisk -rx "dialplan show outbound-twilio" 2>/dev/null)
if echo "$DIALPLAN_OUT3" | grep -q "outbound-twilio"; then
    pass "Contexto outbound-twilio existe en el dialplan"
else
    fail "Contexto outbound-twilio NO existe"
fi

# -------------------------------------------------------
section "12. FIREWALL"
# -------------------------------------------------------

if command -v ufw &>/dev/null; then
    UFW_STATUS=$(ufw status 2>/dev/null)
    if echo "$UFW_STATUS" | grep -q "5060"; then
        pass "UFW tiene regla para puerto 5060"
    else
        warn "UFW no tiene regla explícita para puerto 5060"
    fi
elif command -v firewall-cmd &>/dev/null; then
    info "firewalld detectado — verifica manualmente con: firewall-cmd --list-rich-rules"
else
    info "No se detectó firewall activo (iptables directo o cloud firewall)"
fi

# -------------------------------------------------------
section "RESUMEN"
# -------------------------------------------------------

echo ""
echo "============================================="
echo -e " ${GREEN}PASSED: $PASS${NC}"
echo -e " ${RED}FAILED: $FAIL${NC}"
echo -e " ${YELLOW}WARNINGS: $WARN${NC}"
echo "============================================="

if [ $FAIL -gt 0 ]; then
    echo -e "\n${RED}Hay $FAIL pruebas fallidas. Revisa los errores arriba.${NC}"
    exit 1
elif [ $WARN -gt 0 ]; then
    echo -e "\n${YELLOW}Todo OK pero hay $WARN advertencias. Revisa si aplican a tu entorno.${NC}"
    exit 0
else
    echo -e "\n${GREEN}¡Todo OK! La configuración está lista para pruebas funcionales.${NC}"
    exit 0
fi
