#!/usr/bin/env bash
# =============================================================================
# ufw-rules.sh — Reglas de firewall UFW para Asterisk + Twilio
# =============================================================================
# Uso: sudo bash ufw-rules.sh
# Requisito: ufw instalado (sudo apt install ufw)
#
# IMPORTANTE:
#   - Revisar las IPs de Twilio antes de aplicar. Estas son las oficiales
#     documentadas para Elastic SIP Trunking. Verificar en:
#     https://www.twilio.com/docs/sip-trunking/technical-reference
#   - El RTP se permite desde cualquier origen (0.0.0.0/0) porque Twilio
#     media puede originarse desde IPs de AWS dinámicas.
#   - Para administración SSH, reemplaza TU_IP_ADMIN con tu IP real.
# =============================================================================

set -euo pipefail

echo "============================================"
echo " Aplicando reglas UFW para Asterisk+Twilio"
echo "============================================"

# ---------------------------------------------------------------------------
# 0. Verificación de root
# ---------------------------------------------------------------------------
if [[ $EUID -ne 0 ]]; then
  echo "ERROR: Este script debe ejecutarse como root (sudo)"
  exit 1
fi

# ---------------------------------------------------------------------------
# 1. Política por defecto: denegar todo, permitir salida
# ---------------------------------------------------------------------------
echo "[1/6] Estableciendo políticas por defecto..."
ufw default deny incoming
ufw default allow outgoing
ufw default deny forward

# ---------------------------------------------------------------------------
# 2. SSH — NO cerrar SSH antes de aplicar reglas
# ---------------------------------------------------------------------------
echo "[2/6] Permitiendo SSH..."
# Permite SSH desde cualquier origen (ajustar a IP de admin en producción)
ufw allow 22/tcp comment "SSH administracion"
# Para restringir a una IP específica:
# ufw allow from TU_IP_ADMIN to any port 22 proto tcp comment "SSH admin restringido"

# ---------------------------------------------------------------------------
# 3. SIP Signaling — Puerto 5060 UDP
# ---------------------------------------------------------------------------
echo "[3/6] Abriendo SIP 5060/UDP..."

# IPs oficiales de señalización Twilio Elastic SIP Trunking
# Fuente: https://www.twilio.com/docs/sip-trunking/technical-reference
# (Actualizar si Twilio publica nuevos rangos)

TWILIO_SIP_IPS=(
  "54.172.60.0/30"      # us-east-1 Virginia
  "54.244.51.0/30"      # us-west-2 Oregon
  "54.171.127.192/30"   # eu-west-1 Irlanda
  "35.156.191.128/30"   # eu-central-1 Frankfurt
  "54.65.63.192/30"     # ap-northeast-1 Tokio
  "54.169.127.128/30"   # ap-southeast-1 Singapur
  "54.252.254.64/30"    # ap-southeast-2 Sydney
  "177.71.206.192/30"   # sa-east-1 São Paulo
  "3.122.181.0/30"      # eu-central-1 adicional
  "3.112.79.0/30"       # ap-northeast-1 adicional
  "3.24.15.0/30"        # ap-southeast-2 adicional
  "3.25.41.0/30"        # ap-southeast-2 adicional
  "13.211.156.0/30"     # ap-southeast-2 adicional
)

for ip in "${TWILIO_SIP_IPS[@]}"; do
  echo "  Permitiendo SIP desde ${ip}"
  ufw allow from "${ip}" to any port 5060 proto udp comment "Twilio SIP signaling ${ip}"
done

# También permitir SIP desde softphones internos (ajustar a tu LAN)
ufw allow from 192.168.0.0/16 to any port 5060 proto udp comment "SIP interno LAN"
ufw allow from 10.0.0.0/8     to any port 5060 proto udp comment "SIP interno RFC1918"
ufw allow from 172.16.0.0/12  to any port 5060 proto udp comment "SIP interno RFC1918"

# ---------------------------------------------------------------------------
# 4. RTP Media — Puertos 10000-20000 UDP
# ---------------------------------------------------------------------------
echo "[4/6] Abriendo RTP 10000-20000/UDP..."

# RTP desde Twilio: Twilio media viene de IPs dinámicas de AWS.
# Se recomienda permitir desde cualquier origen para el rango RTP.
# Si quieres restringir, usa solo los rangos conocidos de Twilio Media.
ufw allow 10000:20000/udp comment "RTP media Asterisk (Twilio y softphones)"

# ---------------------------------------------------------------------------
# 5. ICMP — Ping (opcional, útil para diagnóstico)
# ---------------------------------------------------------------------------
echo "[5/6] Permitiendo ICMP ping..."
ufw allow in on any to any proto icmp comment "ICMP ping diagnostico"

# ---------------------------------------------------------------------------
# 6. Habilitar UFW
# ---------------------------------------------------------------------------
echo "[6/6] Habilitando UFW..."
echo "y" | ufw enable
ufw status verbose

echo ""
echo "============================================"
echo " Reglas UFW aplicadas correctamente"
echo "============================================"
echo ""
echo "VERIFICA con: sudo ufw status numbered"
echo "DESHABILITAR con: sudo ufw disable"
