# 05. Firewall

Reglas para permitir SIP y RTP entre Asterisk y Twilio.

## Puertos a abrir

| Puerto | Protocolo | Uso |
|--------|-----------|-----|
| 5060 | UDP | SIP signaling |
| 10000-20000 | UDP | RTP (ajustar según rtp.conf) |

## ufw (Debian/Ubuntu)

```bash
# Permitir SSH primero para no bloquear acceso
sudo ufw allow 22/tcp

# SIP
sudo ufw allow 5060/udp

# RTP (rango de rtp.conf)
sudo ufw allow 10000:20000/udp

# Activar
sudo ufw enable
sudo ufw status numbered
```

## firewalld (RHEL/CentOS/Fedora)

```bash
sudo firewall-cmd --permanent --add-port=5060/udp
sudo firewall-cmd --permanent --add-port=10000-20000/udp
sudo firewall-cmd --reload
sudo firewall-cmd --list-all
```

## iptables (manual)

```bash
iptables -A INPUT -p udp --dport 5060 -j ACCEPT
iptables -A INPUT -p udp --dport 10000:20000 -j ACCEPT
```

## IPs de Twilio (opcional, restricción por origen)

Si quieres restringir el tráfico entrante solo a IPs de Twilio:

```bash
# Ejemplo: solo permitir SIP desde rangos Twilio (Virginia)
# Consultar IPs actuales: https://www.twilio.com/docs/sip-trunking/ip-addresses
sudo ufw allow from 54.172.60.0/30 to any port 5060 proto udp
sudo ufw allow from 168.86.128.0/18 to any port 10000:20000 proto udp
```

**Nota**: Si restringes por IP, debes incluir todos los rangos de las regiones que uses. Para empezar, es más simple permitir 5060 y RTP desde cualquier origen y confiar en el identify de PJSIP.

## Verificación

```bash
# Puertos en escucha
ss -ulnp | grep -E "5060|10000"

# Desde otro host (reemplazar IP_ASTERISK)
nc -vzu IP_ASTERISK 5060
```
