#!/usr/bin/env bash
# =============================================================================
# iptables-rules.sh — Reglas iptables para Asterisk + Twilio
# =============================================================================
# Uso: sudo bash iptables-rules.sh
# Para persistir: sudo apt install iptables-persistent && netfilter-persistent save
#
# Equivalente al script ufw-rules.sh pero usando iptables directamente.
# Útil en entornos donde UFW no está disponible.
# =============================================================================

set -euo pipefail

echo "================================================"
echo " Aplicando reglas iptables para Asterisk+Twilio"
echo "================================================"

if [[ $EUID -ne 0 ]]; then
  echo "ERROR: Este script debe ejecutarse como root (sudo)"
  exit 1
fi

# ---------------------------------------------------------------------------
# IPs de señalización Twilio
# ---------------------------------------------------------------------------
TWILIO_SIP_IPS=(
  "54.172.60.0/30"
  "54.244.51.0/30"
  "54.171.127.192/30"
  "35.156.191.128/30"
  "54.65.63.192/30"
  "54.169.127.128/30"
  "54.252.254.64/30"
  "177.71.206.192/30"
  "3.122.181.0/30"
  "3.112.79.0/30"
  "3.24.15.0/30"
  "3.25.41.0/30"
  "13.211.156.0/30"
)

# ---------------------------------------------------------------------------
# 1. Flush reglas existentes (CUIDADO en producción: esto borra TODO)
# ---------------------------------------------------------------------------
echo "[1/5] Limpiando reglas existentes..."
iptables -F INPUT
iptables -F OUTPUT
iptables -F FORWARD

# ---------------------------------------------------------------------------
# 2. Política por defecto
# ---------------------------------------------------------------------------
echo "[2/5] Políticas por defecto..."
iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT ACCEPT

# ---------------------------------------------------------------------------
# 3. Reglas básicas
# ---------------------------------------------------------------------------
echo "[3/5] Reglas básicas..."

# Loopback siempre permitido
iptables -A INPUT -i lo -j ACCEPT

# Conexiones establecidas/relacionadas
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# SSH
iptables -A INPUT -p tcp --dport 22 -j ACCEPT -m comment --comment "SSH"

# ICMP ping
iptables -A INPUT -p icmp --icmp-type echo-request -j ACCEPT -m comment --comment "ICMP ping"

# ---------------------------------------------------------------------------
# 4. SIP 5060/UDP — Solo desde IPs de Twilio y LAN
# ---------------------------------------------------------------------------
echo "[4/5] Reglas SIP y RTP..."

for ip in "${TWILIO_SIP_IPS[@]}"; do
  echo "  Permitiendo SIP desde ${ip}"
  iptables -A INPUT -p udp --dport 5060 -s "${ip}" -j ACCEPT \
    -m comment --comment "Twilio SIP ${ip}"
done

# SIP desde redes internas RFC1918
iptables -A INPUT -p udp --dport 5060 -s 192.168.0.0/16 -j ACCEPT -m comment --comment "SIP LAN"
iptables -A INPUT -p udp --dport 5060 -s 10.0.0.0/8     -j ACCEPT -m comment --comment "SIP RFC1918"
iptables -A INPUT -p udp --dport 5060 -s 172.16.0.0/12  -j ACCEPT -m comment --comment "SIP RFC1918"

# RTP 10000-20000/UDP — Cualquier origen (Twilio media es dinámico)
iptables -A INPUT -p udp --dport 10000:20000 -j ACCEPT -m comment --comment "RTP media"

# ---------------------------------------------------------------------------
# 5. Guardar reglas
# ---------------------------------------------------------------------------
echo "[5/5] Guardando reglas..."
if command -v netfilter-persistent &>/dev/null; then
  netfilter-persistent save
  echo "Reglas guardadas con netfilter-persistent"
elif command -v iptables-save &>/dev/null; then
  iptables-save > /etc/iptables/rules.v4 2>/dev/null || \
  iptables-save > /tmp/iptables-asterisk-twilio.rules
  echo "Reglas guardadas. Si /etc/iptables/rules.v4 no existe, revisar /tmp/"
fi

echo ""
iptables -L INPUT -n --line-numbers -v
echo ""
echo "================================================"
echo " Reglas iptables aplicadas"
echo "================================================"
echo "Para instalar persistencia: sudo apt install iptables-persistent"
echo "Para guardar: sudo netfilter-persistent save"
