#!/bin/bash
# =============================================================================
# firewall-setup.sh — Reglas de firewall para Twilio Elastic SIP Trunk
# =============================================================================
# Configura iptables/ufw para permitir tráfico SIP y RTP desde Twilio.
#
# IPs oficiales de Twilio para Elastic SIP Trunking:
#   https://www.twilio.com/docs/sip-trunking/ip-addresses
#
# EJECUTAR COMO ROOT: sudo bash firewall-setup.sh [ufw|iptables|firewalld]
# =============================================================================

set -euo pipefail

FIREWALL_TYPE="${1:-detect}"

# --- IPs de señalización SIP de Twilio (todas las regiones) ---
TWILIO_SIG_IPS=(
    "54.172.60.0/30"      # North America — Virginia
    "54.244.51.0/30"      # North America — Oregon
    "54.171.127.192/30"   # Europe — Ireland
    "35.156.191.128/30"   # Europe — Frankfurt
    "54.65.63.192/30"     # Asia Pacific — Tokyo
    "54.169.127.128/30"   # Asia Pacific — Singapore
    "54.252.254.64/30"    # Asia Pacific — Sydney
    "177.71.206.192/30"   # South America — São Paulo
)

# --- IPs de media RTP de Twilio (rango global) ---
TWILIO_MEDIA_IP="168.86.128.0/18"

# --- Puertos ---
SIP_PORT="5060"
RTP_START="10000"
RTP_END="20000"

echo "============================================="
echo " Firewall Setup — Twilio Elastic SIP Trunk"
echo "============================================="
echo ""

# Detectar firewall automáticamente si no se especificó
if [ "$FIREWALL_TYPE" = "detect" ]; then
    if command -v ufw &>/dev/null && ufw status 2>/dev/null | grep -q "active"; then
        FIREWALL_TYPE="ufw"
    elif command -v firewall-cmd &>/dev/null && systemctl is-active --quiet firewalld 2>/dev/null; then
        FIREWALL_TYPE="firewalld"
    elif command -v iptables &>/dev/null; then
        FIREWALL_TYPE="iptables"
    else
        echo "ERROR: No se detectó firewall. Instala ufw, firewalld o iptables."
        exit 1
    fi
fi

echo "Firewall detectado/seleccionado: $FIREWALL_TYPE"
echo ""

case "$FIREWALL_TYPE" in

# =============================================================================
# UFW
# =============================================================================
ufw)
    echo "--- Configurando UFW ---"
    echo ""

    # SIP señalización desde Twilio
    for ip in "${TWILIO_SIG_IPS[@]}"; do
        echo "Permitiendo SIP (UDP $SIP_PORT) desde $ip"
        ufw allow from "$ip" to any port "$SIP_PORT" proto udp comment "Twilio SIP Signaling"
    done

    # RTP media desde Twilio
    echo "Permitiendo RTP (UDP $RTP_START:$RTP_END) desde $TWILIO_MEDIA_IP"
    ufw allow from "$TWILIO_MEDIA_IP" to any port "$RTP_START:$RTP_END" proto udp comment "Twilio RTP Media"

    # SIP desde LAN (para extensiones internas si aplica)
    echo "Permitiendo SIP desde red local 192.168.0.0/16"
    ufw allow from 192.168.0.0/16 to any port "$SIP_PORT" proto udp comment "LAN SIP"
    ufw allow from 10.0.0.0/8 to any port "$SIP_PORT" proto udp comment "LAN SIP"

    # RTP desde LAN
    ufw allow from 192.168.0.0/16 to any port "$RTP_START:$RTP_END" proto udp comment "LAN RTP"
    ufw allow from 10.0.0.0/8 to any port "$RTP_START:$RTP_END" proto udp comment "LAN RTP"

    echo ""
    echo "UFW configurado. Estado actual:"
    ufw status numbered
    ;;

# =============================================================================
# IPTABLES
# =============================================================================
iptables)
    echo "--- Configurando iptables ---"
    echo ""

    # SIP señalización desde Twilio
    for ip in "${TWILIO_SIG_IPS[@]}"; do
        echo "Permitiendo SIP (UDP $SIP_PORT) desde $ip"
        iptables -A INPUT -p udp -s "$ip" --dport "$SIP_PORT" -j ACCEPT \
            -m comment --comment "Twilio SIP Signaling"
    done

    # RTP media desde Twilio
    echo "Permitiendo RTP (UDP $RTP_START:$RTP_END) desde $TWILIO_MEDIA_IP"
    iptables -A INPUT -p udp -s "$TWILIO_MEDIA_IP" --dport "$RTP_START:$RTP_END" -j ACCEPT \
        -m comment --comment "Twilio RTP Media"

    # SIP desde LAN
    iptables -A INPUT -p udp -s 192.168.0.0/16 --dport "$SIP_PORT" -j ACCEPT \
        -m comment --comment "LAN SIP"
    iptables -A INPUT -p udp -s 10.0.0.0/8 --dport "$SIP_PORT" -j ACCEPT \
        -m comment --comment "LAN SIP"

    # RTP desde LAN
    iptables -A INPUT -p udp -s 192.168.0.0/16 --dport "$RTP_START:$RTP_END" -j ACCEPT \
        -m comment --comment "LAN RTP"
    iptables -A INPUT -p udp -s 10.0.0.0/8 --dport "$RTP_START:$RTP_END" -j ACCEPT \
        -m comment --comment "LAN RTP"

    echo ""
    echo "iptables configurado. Reglas actuales:"
    iptables -L INPUT -n --line-numbers | grep -E "(Twilio|LAN)"

    echo ""
    echo "IMPORTANTE: Para persistir estas reglas después de reinicio:"
    echo "  Debian/Ubuntu: apt install iptables-persistent && netfilter-persistent save"
    echo "  CentOS/RHEL:   service iptables save"
    ;;

# =============================================================================
# FIREWALLD
# =============================================================================
firewalld)
    echo "--- Configurando firewalld ---"
    echo ""

    # SIP señalización desde Twilio
    for ip in "${TWILIO_SIG_IPS[@]}"; do
        echo "Permitiendo SIP (UDP $SIP_PORT) desde $ip"
        firewall-cmd --permanent --add-rich-rule="rule family=ipv4 source address=$ip port port=$SIP_PORT protocol=udp accept"
    done

    # RTP media desde Twilio
    echo "Permitiendo RTP (UDP $RTP_START-$RTP_END) desde $TWILIO_MEDIA_IP"
    firewall-cmd --permanent --add-rich-rule="rule family=ipv4 source address=$TWILIO_MEDIA_IP port port=$RTP_START-$RTP_END protocol=udp accept"

    # SIP desde LAN
    firewall-cmd --permanent --add-rich-rule="rule family=ipv4 source address=192.168.0.0/16 port port=$SIP_PORT protocol=udp accept"
    firewall-cmd --permanent --add-rich-rule="rule family=ipv4 source address=10.0.0.0/8 port port=$SIP_PORT protocol=udp accept"

    # RTP desde LAN
    firewall-cmd --permanent --add-rich-rule="rule family=ipv4 source address=192.168.0.0/16 port port=$RTP_START-$RTP_END protocol=udp accept"
    firewall-cmd --permanent --add-rich-rule="rule family=ipv4 source address=10.0.0.0/8 port port=$RTP_START-$RTP_END protocol=udp accept"

    firewall-cmd --reload
    echo ""
    echo "firewalld configurado. Reglas actuales:"
    firewall-cmd --list-rich-rules
    ;;

*)
    echo "Uso: $0 [ufw|iptables|firewalld]"
    exit 1
    ;;
esac

echo ""
echo "============================================="
echo " Resumen de puertos abiertos"
echo "============================================="
echo " SIP:  UDP $SIP_PORT (señalización)"
echo " RTP:  UDP $RTP_START-$RTP_END (media/audio)"
echo ""
echo " Fuentes permitidas:"
echo "   Twilio Signaling: ${TWILIO_SIG_IPS[*]}"
echo "   Twilio Media:     $TWILIO_MEDIA_IP"
echo "   LAN:              192.168.0.0/16, 10.0.0.0/8"
echo "============================================="
echo ""
echo "SIGUIENTE PASO: verifica puertos con 'ss -ulnp | grep -E \"5060|10000\"'"
