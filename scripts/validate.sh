#!/usr/bin/env bash
# =============================================================================
# validate.sh — Script de validación completo para Asterisk + Twilio
# =============================================================================
# Uso: sudo bash validate.sh
# Ejecuta todos los pasos de verificación pre y post configuración.
# =============================================================================

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

ok()   { echo -e "${GREEN}[OK]${NC}    $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $*"; }
err()  { echo -e "${RED}[ERROR]${NC} $*"; }
info() { echo -e "${CYAN}[INFO]${NC}  $*"; }

echo "============================================================"
echo "  Validación Asterisk + Twilio Elastic SIP Trunking"
echo "  $(date)"
echo "============================================================"
echo ""

# ---------------------------------------------------------------------------
# 1. SISTEMA OPERATIVO Y REQUISITOS
# ---------------------------------------------------------------------------
echo -e "${CYAN}=== 1. SISTEMA OPERATIVO Y REQUISITOS ===${NC}"

info "OS: $(cat /etc/os-release | grep PRETTY_NAME | cut -d= -f2 | tr -d '"')"
info "Kernel: $(uname -r)"

if command -v asterisk &>/dev/null; then
  ASTERISK_VER=$(asterisk -V 2>/dev/null | head -1)
  ok "Asterisk instalado: ${ASTERISK_VER}"
else
  err "Asterisk NO está instalado. Ejecuta: sudo bash scripts/install-asterisk.sh"
fi

if asterisk -rx "core show version" &>/dev/null 2>&1; then
  ok "Asterisk está corriendo"
else
  warn "Asterisk no está corriendo. Iniciar con: sudo systemctl start asterisk"
fi

echo ""

# ---------------------------------------------------------------------------
# 2. CONECTIVIDAD DE RED
# ---------------------------------------------------------------------------
echo -e "${CYAN}=== 2. CONECTIVIDAD DE RED ===${NC}"

# Detectar IP pública
PUBLIC_IP=$(curl -s --max-time 5 ifconfig.me 2>/dev/null || \
            curl -s --max-time 5 icanhazip.com 2>/dev/null || \
            echo "NO_DETECTADA")
info "IP pública detectada: ${PUBLIC_IP}"

# Detectar IP privada
PRIVATE_IP=$(hostname -I 2>/dev/null | awk '{print $1}' || echo "NO_DETECTADA")
info "IP privada detectada: ${PRIVATE_IP}"

# Verificar si hay NAT
if [[ "${PUBLIC_IP}" != "${PRIVATE_IP}" && "${PUBLIC_IP}" != "NO_DETECTADA" ]]; then
  warn "NAT detectado: IP pública (${PUBLIC_IP}) ≠ IP privada (${PRIVATE_IP})"
  info "Asegúrate de que external_signaling_address=${PUBLIC_IP} en pjsip.conf"
else
  ok "Sin NAT o no se pudo determinar"
fi

# Resolución DNS del dominio de Twilio
echo ""
info "Verificando resolución DNS de dominios Twilio..."
TWILIO_DOMAINS=(
  "pstn.twilio.com"
  "sip.twilio.com"
)
for domain in "${TWILIO_DOMAINS[@]}"; do
  if host "${domain}" &>/dev/null 2>&1; then
    RESOLVED_IP=$(host "${domain}" | grep "has address" | head -1 | awk '{print $NF}')
    ok "DNS: ${domain} → ${RESOLVED_IP}"
  else
    err "No se pudo resolver DNS: ${domain} (verificar /etc/resolv.conf)"
  fi
done

echo ""

# ---------------------------------------------------------------------------
# 3. PUERTOS Y FIREWALL
# ---------------------------------------------------------------------------
echo -e "${CYAN}=== 3. PUERTOS Y FIREWALL ===${NC}"

# Verificar si el puerto SIP 5060 está escuchando
if ss -ulnp 2>/dev/null | grep -q ":5060 "; then
  ok "Puerto 5060/UDP está escuchando (Asterisk SIP)"
elif netstat -ulnp 2>/dev/null | grep -q ":5060 "; then
  ok "Puerto 5060/UDP está escuchando (Asterisk SIP)"
else
  warn "Puerto 5060/UDP no detectado. Verificar si Asterisk está corriendo y PJSIP cargado."
fi

# Verificar rango RTP
info "Verificando rango RTP (10000-20000/UDP)..."
RTP_CHECK=$(ss -ulnp 2>/dev/null | awk -F: '{print $2}' | awk '{print $1}' | \
            sort -n | awk 'NR==1{min=$1} {max=$1} END{print min"-"max}' 2>/dev/null || echo "no disponible")
info "Puertos UDP activos (sample): ${RTP_CHECK}"

# Firewall status
if command -v ufw &>/dev/null; then
  UFW_STATUS=$(ufw status | head -1)
  info "UFW status: ${UFW_STATUS}"
  if ufw status | grep -q "5060"; then
    ok "UFW: Puerto 5060 tiene regla definida"
  else
    warn "UFW: No se encontró regla para puerto 5060. Ejecutar: sudo bash firewall/ufw-rules.sh"
  fi
elif command -v nft &>/dev/null && nft list ruleset &>/dev/null 2>&1; then
  info "nftables activo"
  if nft list ruleset | grep -q "5060"; then
    ok "nftables: Puerto 5060 tiene regla definida"
  else
    warn "nftables: No hay regla para 5060. Ejecutar: sudo nft -f firewall/nftables-rules.nft"
  fi
elif iptables -L -n &>/dev/null 2>&1; then
  info "iptables disponible"
  if iptables -L INPUT -n | grep -q "5060"; then
    ok "iptables: Puerto 5060 tiene regla"
  else
    warn "iptables: No hay regla para 5060. Ejecutar: sudo bash firewall/iptables-rules.sh"
  fi
else
  info "No se detectó firewall activo (verificar con proveedor cloud si hay security groups)"
fi

echo ""

# ---------------------------------------------------------------------------
# 4. ASTERISK — ESTADO PJSIP
# ---------------------------------------------------------------------------
echo -e "${CYAN}=== 4. ESTADO PJSIP EN ASTERISK ===${NC}"

if ! command -v asterisk &>/dev/null || ! asterisk -rx "core show version" &>/dev/null 2>&1; then
  warn "Asterisk no disponible, saltando validación PJSIP"
else

  echo ""
  info "--- pjsip show transports ---"
  asterisk -rx "pjsip show transports" 2>/dev/null || warn "Error ejecutando comando"

  echo ""
  info "--- pjsip show endpoints ---"
  asterisk -rx "pjsip show endpoints" 2>/dev/null || warn "Error ejecutando comando"

  echo ""
  info "--- pjsip show aors ---"
  asterisk -rx "pjsip show aors" 2>/dev/null || warn "Error ejecutando comando"

  echo ""
  info "--- pjsip show identifies ---"
  asterisk -rx "pjsip show identifies" 2>/dev/null || warn "Error ejecutando comando"

  echo ""
  info "--- Estado del módulo res_pjsip ---"
  if asterisk -rx "module show like res_pjsip" 2>/dev/null | grep -q "res_pjsip.so"; then
    ok "Módulo res_pjsip cargado"
  else
    err "Módulo res_pjsip NO cargado. Verificar configuración y logs."
  fi

  echo ""
  info "--- Canales activos ---"
  asterisk -rx "core show channels" 2>/dev/null || warn "Error ejecutando comando"

fi

echo ""

# ---------------------------------------------------------------------------
# 5. CONECTIVIDAD HACIA TWILIO
# ---------------------------------------------------------------------------
echo -e "${CYAN}=== 5. CONECTIVIDAD HACIA TWILIO ===${NC}"

# Test de alcanzabilidad a IPs de señalización Twilio
TWILIO_TEST_IPS=(
  "54.172.60.1"   # us-east-1
  "54.244.51.1"   # us-west-2
  "54.171.127.193" # eu-west-1
)

for ip in "${TWILIO_TEST_IPS[@]}"; do
  if ping -c 1 -W 2 "${ip}" &>/dev/null 2>&1; then
    ok "Ping OK a ${ip}"
  else
    warn "Sin respuesta ICMP a ${ip} (puede estar filtrado por Twilio, es normal)"
  fi
done

# Test de conectividad TCP/UDP a SIP port (nmap si disponible)
if command -v nc &>/dev/null; then
  info "Probando conectividad UDP 5060 hacia Twilio (pstn.twilio.com)..."
  TWILIO_IP=$(host pstn.twilio.com 2>/dev/null | grep "has address" | head -1 | awk '{print $NF}' || echo "")
  if [[ -n "${TWILIO_IP}" ]]; then
    # nc en UDP es limitado pero verifica que la ruta existe
    timeout 3 nc -zu "${TWILIO_IP}" 5060 2>/dev/null && ok "Puerto 5060/UDP alcanzable a ${TWILIO_IP}" \
      || warn "No se confirma 5060/UDP (normal para UDP, no indica falla)"
  fi
fi

echo ""

# ---------------------------------------------------------------------------
# 6. ARCHIVOS DE CONFIGURACIÓN
# ---------------------------------------------------------------------------
echo -e "${CYAN}=== 6. ARCHIVOS DE CONFIGURACIÓN ===${NC}"

ASTERISK_CONF_DIR="/etc/asterisk"
FILES_TO_CHECK=(
  "pjsip.conf"
  "rtp.conf"
  "extensions.conf"
)

for f in "${FILES_TO_CHECK[@]}"; do
  if [[ -f "${ASTERISK_CONF_DIR}/${f}" ]]; then
    ok "Existe: ${ASTERISK_CONF_DIR}/${f}"
    # Verificar que no haya variables sin reemplazar
    if grep -q "YOUR_PUBLIC_IP\|YOUR_TRUNK_DOMAIN\|YOUR_DID_1\|YOUR_CALLER_ID" \
       "${ASTERISK_CONF_DIR}/${f}" 2>/dev/null; then
      warn "  → Hay variables sin reemplazar en ${f}. Editar antes de usar."
    else
      ok "  → No se detectan variables de placeholder en ${f}"
    fi
  else
    err "NO existe: ${ASTERISK_CONF_DIR}/${f}"
    info "  Copiar con: sudo cp asterisk/${f} ${ASTERISK_CONF_DIR}/${f}"
  fi
done

echo ""

# ---------------------------------------------------------------------------
# 7. RESUMEN Y PRÓXIMOS PASOS
# ---------------------------------------------------------------------------
echo -e "${CYAN}=== 7. RESUMEN ===${NC}"
echo ""
echo "Comandos útiles en Asterisk CLI:"
echo "  sudo asterisk -rvvv                    # Consola interactiva"
echo "  asterisk -rx 'pjsip set logger on'     # Activar log PJSIP"
echo "  asterisk -rx 'core set verbose 5'      # Verbosidad máxima"
echo "  asterisk -rx 'core set debug 5'        # Debug máximo"
echo "  asterisk -rx 'dialplan reload'         # Recargar extensions.conf"
echo "  asterisk -rx 'module reload res_pjsip.so' # Recargar PJSIP"
echo "  asterisk -rx 'core restart now'        # Reiniciar Asterisk"
echo ""
echo "Para probar llamada saliente (desde CLI Asterisk):"
echo "  asterisk -rx \"channel originate PJSIP/+15551234567@twilio-trunk application Playback demo-echotest\""
echo ""
echo "Para ver logs en tiempo real:"
echo "  tail -f /var/log/asterisk/full"
echo ""
echo "============================================================"
echo "  Validación completada: $(date)"
echo "============================================================"
