# 08. Plan de rollback

Si algo falla, restaurar la configuración anterior.

## Pasos de rollback

### 1. Restaurar archivos de configuración

```bash
# Listar backups disponibles
ls -la /etc/asterisk/*.bak.*

# Restaurar (ajustar fecha del backup)
sudo cp /etc/asterisk/pjsip.conf.bak.YYYYMMDD /etc/asterisk/pjsip.conf
sudo cp /etc/asterisk/rtp.conf.bak.YYYYMMDD /etc/asterisk/rtp.conf
sudo cp /etc/asterisk/extensions.conf.bak.YYYYMMDD /etc/asterisk/extensions.conf
```

### 2. Recargar Asterisk

```bash
sudo asterisk -rx "core reload"
# o
sudo systemctl restart asterisk
```

### 3. Verificar

```bash
asterisk -rx "pjsip show endpoints"
asterisk -rx "core show channels"
```

### 4. En Twilio

Si deshabilitaste algo en Twilio:

- Desasociar IP ACL del trunk (o agregar IP temporal)
- Revisar Origination/Termination si se modificaron

## Checklist pre-rollback

- [ ] Tener backups de pjsip.conf, rtp.conf, extensions.conf
- [ ] Anotar cambios hechos en Twilio
- [ ] Comunicar a usuarios el mantenimiento
