# 00. Inicio rápido

Guía condensada para poner en marcha la troncal en el menor tiempo.

## 1. Validar prerequisitos

```bash
# IP pública (anotar para Twilio IP ACL)
curl -s ifconfig.me

# Asterisk y PJSIP
asterisk -V
asterisk -rx "module show like pjsip"
```

## 2. Twilio (Console)

1. Crear Trunk → anotar Trunk SID
2. **Termination**: agregar URI `midominio.pstn.twilio.com`, crear IP ACL con tu IP pública, asociar
3. **Origination**: agregar `sip:entrada@TU_IP:5060` (o FQDN)
4. **Phone Numbers**: asociar tu DID

## 3. Asterisk

```bash
# Backup
sudo cp /etc/asterisk/pjsip.conf /etc/asterisk/pjsip.conf.bak
sudo cp /etc/asterisk/extensions.conf /etc/asterisk/extensions.conf.bak

# Reemplazar en los archivos:
# - miempresa.pstn.twilio.com → tu Termination URI
# - +573001234567 → tu DID

sudo cp asterisk/pjsip.conf /etc/asterisk/
sudo cp asterisk/rtp.conf /etc/asterisk/
sudo cp asterisk/extensions.conf /etc/asterisk/

sudo asterisk -rx "core reload"
```

## 4. Firewall

```bash
sudo ufw allow 5060/udp
sudo ufw allow 10000:20000/udp
sudo ufw enable
```

## 5. Probar

```bash
./scripts/validacion.sh
```

- **Saliente**: marcar 9 + número desde extensión 1001
- **Entrante**: llamar al DID desde celular

## Documentación detallada

Ver `01-arquitectura.md` a `09-checklist-produccion.md`.
