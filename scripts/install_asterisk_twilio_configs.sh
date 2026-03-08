#!/usr/bin/env bash
set -euo pipefail

# Copia ejemplos del repo a /etc/asterisk con backup previo.
# Uso:
#   sudo ./scripts/install_asterisk_twilio_configs.sh

SRC_DIR="/workspace/examples/asterisk"
DST_DIR="/etc/asterisk"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="${DST_DIR}/backup_twilio_${STAMP}"

if [[ ! -d "${DST_DIR}" ]]; then
  echo "ERROR: ${DST_DIR} no existe."
  exit 1
fi

echo "Creando backup en ${BACKUP_DIR}"
mkdir -p "${BACKUP_DIR}"

for f in pjsip.conf rtp.conf extensions.conf; do
  if [[ -f "${DST_DIR}/${f}" ]]; then
    cp -a "${DST_DIR}/${f}" "${BACKUP_DIR}/${f}"
    echo "Backup: ${DST_DIR}/${f} -> ${BACKUP_DIR}/${f}"
  else
    echo "Aviso: ${DST_DIR}/${f} no existe, se creara nuevo."
  fi
done

echo "Copiando nuevos archivos desde ${SRC_DIR}"
install -m 0644 "${SRC_DIR}/pjsip.conf" "${DST_DIR}/pjsip.conf"
install -m 0644 "${SRC_DIR}/rtp.conf" "${DST_DIR}/rtp.conf"
install -m 0644 "${SRC_DIR}/extensions.conf" "${DST_DIR}/extensions.conf"

echo "Listo. Recarga recomendada:"
echo "asterisk -rx 'pjsip reload'"
echo "asterisk -rx 'dialplan reload'"
echo "asterisk -rx 'module reload res_rtp_asterisk.so'"
