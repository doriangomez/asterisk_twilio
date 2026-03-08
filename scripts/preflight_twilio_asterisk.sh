#!/usr/bin/env bash
set -euo pipefail

# Uso:
#   ./scripts/preflight_twilio_asterisk.sh <TRUNK_DOMAIN> <DID_E164> <CALLERID_E164>
# Ejemplo:
#   ./scripts/preflight_twilio_asterisk.sh midominio-trunk.pstn.twilio.com +573001112233 +573009998877

TRUNK_DOMAIN="${1:-}"
DID_E164="${2:-}"
CALLERID_E164="${3:-}"

if [[ -z "${TRUNK_DOMAIN}" || -z "${DID_E164}" || -z "${CALLERID_E164}" ]]; then
  echo "ERROR: faltan parametros."
  echo "Uso: $0 <TRUNK_DOMAIN> <DID_E164> <CALLERID_E164>"
  exit 1
fi

echo "==== PRECHECK TWILIO <-> ASTERISK (PJSIP) ===="
echo

echo "[1/10] Sistema operativo"
uname -a || true
echo

echo "[2/10] Version Asterisk"
if command -v asterisk >/dev/null 2>&1; then
  asterisk -V || true
else
  echo "Asterisk no instalado/en PATH (instalar antes de aplicar configs)."
fi
echo

echo "[3/10] IP publica detectada"
PUBIP="$(curl -4 -s https://api.ipify.org || true)"
echo "IP publica: ${PUBIP:-NO_DETECTADA}"
echo

echo "[4/10] Trunk domain DNS"
echo "Trunk: ${TRUNK_DOMAIN}"
if command -v getent >/dev/null 2>&1; then
  getent ahosts "${TRUNK_DOMAIN}" || true
else
  host "${TRUNK_DOMAIN}" || true
fi
echo

echo "[5/10] DID y Caller ID formato E.164"
if [[ "${DID_E164}" =~ ^\+[1-9][0-9]{7,14}$ ]]; then
  echo "DID_E164 OK: ${DID_E164}"
else
  echo "DID_E164 INVALIDO: ${DID_E164}"
fi

if [[ "${CALLERID_E164}" =~ ^\+[1-9][0-9]{7,14}$ ]]; then
  echo "CALLERID_E164 OK: ${CALLERID_E164}"
else
  echo "CALLERID_E164 INVALIDO: ${CALLERID_E164}"
fi
echo

echo "[6/10] Firewall local detectado"
if command -v ufw >/dev/null 2>&1; then
  echo "ufw detectado"
  ufw status || true
else
  echo "ufw no detectado"
fi

if command -v firewall-cmd >/dev/null 2>&1; then
  echo "firewalld detectado"
  firewall-cmd --state || true
else
  echo "firewalld no detectado"
fi

if command -v nft >/dev/null 2>&1; then
  echo "nftables detectado"
  nft list ruleset 2>/dev/null | sed -n '1,60p' || true
else
  echo "nftables no detectado"
fi
echo

echo "[7/10] Puertos SIP/RTP en escucha"
if command -v ss >/dev/null 2>&1; then
  ss -lunp | rg ":(5060|10000|20000)\b" || true
else
  echo "ss no disponible"
fi
echo

echo "[8/10] Twilio CIDRs de referencia (oficial docs)"
echo "Signaling:"
echo "  54.172.60.0/30"
echo "  54.244.51.0/30"
echo "  54.171.127.192/30"
echo "  35.156.191.128/30"
echo "  54.65.63.192/30"
echo "  54.169.127.128/30"
echo "  54.252.254.64/30"
echo "  177.71.206.192/30"
echo "Media:"
echo "  168.86.128.0/18 (UDP, Twilio source ports 10000-60000)"
echo

echo "[9/10] Requisitos minimos de puertos en tu PBX"
echo "Abrir inbound UDP 5060 desde signaling CIDRs Twilio"
echo "Abrir inbound UDP 10000-20000 desde 168.86.128.0/18"
echo

echo "[10/10] Preguntas de salida a produccion (manual)"
echo "- Cloud SG/NACL permite puertos SIP/RTP?"
echo "- Origination URI en Twilio apunta a IP/FQDN publico correcto?"
echo "- DID asociado al trunk correcto?"
echo "- Outbound Caller ID permitido/verificado en Twilio?"
echo "- Codec PCMU/PCMA habilitado?"
echo

echo "PRECHECK FINALIZADO."
