#!/usr/bin/env bash
# =============================================================================
# deploy.sh — Despliegue de configuración Asterisk + Twilio
# =============================================================================
# Uso: sudo bash scripts/deploy.sh
#
# Este script:
#   1. Verifica que las variables de configuración han sido reemplazadas
#   2. Hace backup de la configuración actual
#   3. Copia los nuevos archivos a /etc/asterisk/
#   4. Recarga Asterisk
#   5. Verifica el estado
# =============================================================================

set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'
ok()   { echo -e "${GREEN}[OK]${NC} $*"; }
info() { echo -e "${CYAN}[>>]${NC} $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
err()  { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "${SCRIPT_DIR}")"
ASTERISK_CONF="/etc/asterisk"

[[ $EUID -ne 0 ]] && err "Ejecutar como root: sudo bash scripts/deploy.sh"

echo "=============================================="
echo " Deploy: Asterisk + Twilio Elastic SIP Trunk"
echo " $(date)"
echo "=============================================="

# ---------------------------------------------------------------------------
# 1. Verificar que no haya placeholders sin reemplazar
# ---------------------------------------------------------------------------
info "Verificando que no haya variables de placeholder..."
PLACEHOLDERS=(
  "YOUR_PUBLIC_IP"
  "YOUR_PRIVATE_IP"
  "YOUR_LOCAL_SUBNET"
  "YOUR_TRUNK_DOMAIN"
  "YOUR_CALLER_ID"
  "YOUR_DID_1"
)

ERRORS=0
for placeholder in "${PLACEHOLDERS[@]}"; do
  FILES=$(grep -rl "${placeholder}" "${PROJECT_DIR}/asterisk/" 2>/dev/null || echo "")
  if [[ -n "${FILES}" ]]; then
    warn "Placeholder '${placeholder}' sin reemplazar en: ${FILES}"
    ERRORS=$((ERRORS + 1))
  fi
done

if [[ ${ERRORS} -gt 0 ]]; then
  err "Hay ${ERRORS} placeholder(s) sin reemplazar. Edita los archivos en asterisk/ antes de hacer deploy."
fi
ok "Sin placeholders detectados"

# ---------------------------------------------------------------------------
# 2. Verificar que Asterisk está instalado
# ---------------------------------------------------------------------------
command -v asterisk &>/dev/null || err "Asterisk no está instalado. Ejecutar: sudo bash scripts/install-asterisk.sh"
ok "Asterisk instalado: $(asterisk -V 2>/dev/null | head -1)"

# ---------------------------------------------------------------------------
# 3. Backup de configuración actual
# ---------------------------------------------------------------------------
info "Creando backup de configuración actual..."
bash "${SCRIPT_DIR}/backup.sh" backup
ok "Backup creado"

# ---------------------------------------------------------------------------
# 4. Copiar archivos de configuración
# ---------------------------------------------------------------------------
info "Copiando archivos de configuración a ${ASTERISK_CONF}/..."

for f in pjsip.conf rtp.conf extensions.conf; do
  if [[ -f "${PROJECT_DIR}/asterisk/${f}" ]]; then
    cp "${PROJECT_DIR}/asterisk/${f}" "${ASTERISK_CONF}/${f}"
    chown asterisk:asterisk "${ASTERISK_CONF}/${f}" 2>/dev/null || true
    ok "Copiado: ${f}"
  else
    warn "No encontrado: ${PROJECT_DIR}/asterisk/${f}"
  fi
done

# ---------------------------------------------------------------------------
# 5. Recargar Asterisk
# ---------------------------------------------------------------------------
info "Recargando configuración de Asterisk..."
if asterisk -rx "core show version" &>/dev/null 2>&1; then
  asterisk -rx "module reload res_pjsip.so" 2>/dev/null
  asterisk -rx "module reload res_pjsip_session.so" 2>/dev/null
  asterisk -rx "dialplan reload" 2>/dev/null
  ok "Asterisk recargado (sin reinicio)"
else
  info "Asterisk no está corriendo, iniciando..."
  systemctl start asterisk 2>/dev/null
  sleep 3
  ok "Asterisk iniciado"
fi

# ---------------------------------------------------------------------------
# 6. Verificación rápida post-deploy
# ---------------------------------------------------------------------------
info "Verificación post-deploy..."
sleep 2

echo ""
info "pjsip show transports:"
asterisk -rx "pjsip show transports" 2>/dev/null || warn "No disponible"

echo ""
info "pjsip show endpoints:"
asterisk -rx "pjsip show endpoints" 2>/dev/null || warn "No disponible"

echo ""
ok "Deploy completado. Ejecutar validación completa con:"
echo "   sudo bash scripts/validate.sh"
echo ""
echo "Ver logs:"
echo "   tail -f /var/log/asterisk/full"
