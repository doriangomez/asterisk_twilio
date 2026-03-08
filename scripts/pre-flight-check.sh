#!/bin/bash
# =============================================================================
# pre-flight-check.sh — Verificación de prerrequisitos antes de configurar
# =============================================================================
# Ejecuta ANTES de copiar archivos de configuración.
# Valida que el servidor tiene todo lo necesario para la instalación.
#
# EJECUTAR: sudo bash pre-flight-check.sh
# =============================================================================

set -uo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo "============================================="
echo " Pre-flight Check — Asterisk + Twilio"
echo " $(date)"
echo "============================================="

section() { echo -e "\n${BLUE}=== $1 ===${NC}"; }

# -------------------------------------------------------
section "SISTEMA OPERATIVO"
# -------------------------------------------------------

echo "OS: $(cat /etc/os-release 2>/dev/null | grep PRETTY_NAME | cut -d= -f2 | tr -d '"')"
echo "Kernel: $(uname -r)"
echo "Arch: $(uname -m)"
echo "Hostname: $(hostname)"
echo "Uptime: $(uptime -p 2>/dev/null || uptime)"

# -------------------------------------------------------
section "ASTERISK"
# -------------------------------------------------------

if command -v asterisk &>/dev/null; then
    echo -e "${GREEN}[OK]${NC} Asterisk instalado: $(asterisk -V 2>/dev/null)"
else
    echo -e "${RED}[FAIL]${NC} Asterisk NO está instalado"
    echo "  Instalar con: apt install asterisk (Debian/Ubuntu)"
    echo "  o compilar desde fuente: https://wiki.asterisk.org"
fi

# Verificar módulos PJSIP
if asterisk -rx "module show like res_pjsip" 2>/dev/null | grep -q "res_pjsip.so"; then
    echo -e "${GREEN}[OK]${NC} res_pjsip cargado"
else
    echo -e "${RED}[FAIL]${NC} res_pjsip NO cargado — necesitas Asterisk compilado con PJSIP"
fi

# Verificar que chan_sip NO esté cargado (evitar conflictos)
if asterisk -rx "module show like chan_sip" 2>/dev/null | grep -q "chan_sip.so"; then
    echo -e "${YELLOW}[WARN]${NC} chan_sip está cargado — puede causar conflictos de puerto"
    echo "  Descargar con: asterisk -rx 'module unload chan_sip.so'"
    echo "  O agregar noload = chan_sip.so en modules.conf"
else
    echo -e "${GREEN}[OK]${NC} chan_sip NO está cargado (correcto)"
fi

# -------------------------------------------------------
section "RED"
# -------------------------------------------------------

# IP pública
PUBLIC_IP=$(curl -s -4 ifconfig.me 2>/dev/null || curl -s -4 icanhazip.com 2>/dev/null)
if [ -n "$PUBLIC_IP" ]; then
    echo -e "${GREEN}[OK]${NC} IP pública: $PUBLIC_IP"
else
    echo -e "${YELLOW}[WARN]${NC} No se pudo detectar IP pública"
fi

# IPs locales
echo "IPs locales:"
ip -4 addr show | grep inet | grep -v 127.0.0.1 | awk '{print "  " $2 " (" $NF ")"}'

# DNS
if command -v dig &>/dev/null; then
    echo -e "${GREEN}[OK]${NC} dig disponible"
else
    echo -e "${YELLOW}[WARN]${NC} dig no disponible — instalar con: apt install dnsutils"
fi

# Resolver Twilio
TWILIO_RESOLVE=$(dig +short ashburn.pstn.twilio.com 2>/dev/null)
if [ -n "$TWILIO_RESOLVE" ]; then
    echo -e "${GREEN}[OK]${NC} DNS resuelve Twilio: ashburn.pstn.twilio.com -> $TWILIO_RESOLVE"
else
    echo -e "${YELLOW}[WARN]${NC} No se pudo resolver DNS de Twilio"
fi

# -------------------------------------------------------
section "NAT"
# -------------------------------------------------------

LOCAL_IP=$(hostname -I 2>/dev/null | awk '{print $1}')
if [ -n "$PUBLIC_IP" ] && [ -n "$LOCAL_IP" ]; then
    if [ "$PUBLIC_IP" = "$LOCAL_IP" ]; then
        echo -e "${GREEN}[OK]${NC} Servidor con IP pública directa (sin NAT)"
        echo "  No necesitas external_signaling_address ni external_media_address"
    else
        echo -e "${YELLOW}[INFO]${NC} Servidor detrás de NAT"
        echo "  IP local: $LOCAL_IP"
        echo "  IP pública: $PUBLIC_IP"
        echo "  DEBES configurar en pjsip.conf:"
        echo "    external_signaling_address = $PUBLIC_IP"
        echo "    external_media_address = $PUBLIC_IP"
        echo "    local_net = $(echo $LOCAL_IP | cut -d. -f1-2).0.0/16"
    fi
fi

# -------------------------------------------------------
section "PUERTOS"
# -------------------------------------------------------

if ss -ulnp 2>/dev/null | grep -q ":5060"; then
    echo -e "${GREEN}[OK]${NC} Puerto 5060/UDP en uso:"
    ss -ulnp | grep ":5060"
else
    echo -e "${YELLOW}[INFO]${NC} Puerto 5060/UDP no está en uso (normal si Asterisk no está corriendo)"
fi

# -------------------------------------------------------
section "FIREWALL"
# -------------------------------------------------------

if command -v ufw &>/dev/null; then
    UFW_STATUS=$(ufw status 2>/dev/null | head -1)
    echo "UFW: $UFW_STATUS"
elif command -v firewall-cmd &>/dev/null; then
    FWD_STATUS=$(firewall-cmd --state 2>/dev/null)
    echo "firewalld: $FWD_STATUS"
else
    echo "No se detectó firewall local (ufw/firewalld)"
    echo "Verifica reglas de seguridad del proveedor cloud (AWS SG, GCP FW, Azure NSG, etc.)"
fi

# -------------------------------------------------------
section "ARCHIVOS DE CONFIGURACIÓN EXISTENTES"
# -------------------------------------------------------

CONF_DIR="/etc/asterisk"
for f in pjsip.conf extensions.conf rtp.conf modules.conf; do
    if [ -f "$CONF_DIR/$f" ]; then
        echo -e "  ${GREEN}[EXISTS]${NC} $CONF_DIR/$f ($(wc -l < "$CONF_DIR/$f") líneas)"
    else
        echo -e "  ${YELLOW}[MISSING]${NC} $CONF_DIR/$f"
    fi
done

# -------------------------------------------------------
section "HERRAMIENTAS ÚTILES"
# -------------------------------------------------------

for tool in tcpdump sngrep sipsak ngrep; do
    if command -v "$tool" &>/dev/null; then
        echo -e "  ${GREEN}[OK]${NC} $tool disponible"
    else
        echo -e "  ${YELLOW}[MISSING]${NC} $tool — instalar: apt install $tool"
    fi
done

# -------------------------------------------------------
section "RESUMEN DE DATOS PARA CONFIGURACIÓN"
# -------------------------------------------------------

echo ""
echo "Copia estos datos para rellenar los archivos de configuración:"
echo ""
echo "  IP_PUBLICA = ${PUBLIC_IP:-'NO_DETECTADA'}"
echo "  IP_LOCAL   = ${LOCAL_IP:-'NO_DETECTADA'}"
echo "  NAT        = $([ "$PUBLIC_IP" = "$LOCAL_IP" ] && echo 'NO' || echo 'SÍ')"
echo "  ASTERISK   = $(asterisk -V 2>/dev/null || echo 'NO_INSTALADO')"
echo ""
echo "Datos que DEBES obtener de Twilio Console:"
echo "  TRUNK_SID                  = (Twilio Console > Elastic SIP Trunking)"
echo "  TERMINATION_DOMAIN         = xxx.pstn.twilio.com"
echo "  DID(s)                     = +57XXXXXXXXXX (o tu país)"
echo "  CALLER_ID_SALIENTE         = +57XXXXXXXXXX (número verificado)"
echo ""
