#!/usr/bin/env bash
# =============================================================================
# backup.sh — Backup y Rollback para configuración Asterisk
# =============================================================================
# Uso:
#   sudo bash backup.sh backup    # Crear backup de configuración actual
#   sudo bash backup.sh restore   # Restaurar último backup
#   sudo bash backup.sh list      # Listar backups disponibles
# =============================================================================

set -euo pipefail

BACKUP_DIR="/var/backups/asterisk-twilio"
ASTERISK_CONF="/etc/asterisk"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

[[ $EUID -ne 0 ]] && echo "ERROR: Ejecutar como root" && exit 1

mkdir -p "${BACKUP_DIR}"

case "${1:-backup}" in

  backup)
    BACKUP_FILE="${BACKUP_DIR}/asterisk-conf-${TIMESTAMP}.tar.gz"
    echo "Creando backup: ${BACKUP_FILE}"
    tar -czf "${BACKUP_FILE}" \
      -C / \
      etc/asterisk/ \
      2>/dev/null
    echo "Backup creado: ${BACKUP_FILE}"
    echo "Tamaño: $(du -sh "${BACKUP_FILE}" | cut -f1)"
    # Mantener solo los últimos 10 backups
    ls -t "${BACKUP_DIR}"/asterisk-conf-*.tar.gz 2>/dev/null | tail -n +11 | xargs rm -f 2>/dev/null || true
    echo "Backups disponibles:"
    ls -lh "${BACKUP_DIR}"/asterisk-conf-*.tar.gz 2>/dev/null || echo "  (ninguno)"
    ;;

  restore)
    LATEST=$(ls -t "${BACKUP_DIR}"/asterisk-conf-*.tar.gz 2>/dev/null | head -1 || echo "")
    if [[ -z "${LATEST}" ]]; then
      echo "ERROR: No hay backups disponibles en ${BACKUP_DIR}"
      exit 1
    fi
    echo "Restaurando desde: ${LATEST}"
    echo "¿Continuar? (s/N): "
    read -r CONFIRM
    [[ "${CONFIRM}" != "s" && "${CONFIRM}" != "S" ]] && echo "Cancelado" && exit 0
    # Backup de lo actual antes de restaurar
    CURRENT_BACKUP="${BACKUP_DIR}/asterisk-conf-before-restore-${TIMESTAMP}.tar.gz"
    tar -czf "${CURRENT_BACKUP}" -C / etc/asterisk/ 2>/dev/null
    echo "Backup previo guardado: ${CURRENT_BACKUP}"
    # Restaurar
    tar -xzf "${LATEST}" -C / 2>/dev/null
    echo "Configuración restaurada desde: ${LATEST}"
    echo "Recargando Asterisk..."
    asterisk -rx "core reload" 2>/dev/null || systemctl restart asterisk 2>/dev/null || true
    echo "Listo. Verificar con: sudo bash scripts/validate.sh"
    ;;

  list)
    echo "Backups disponibles en ${BACKUP_DIR}:"
    ls -lh "${BACKUP_DIR}"/asterisk-conf-*.tar.gz 2>/dev/null || echo "  (ninguno)"
    ;;

  *)
    echo "Uso: sudo bash backup.sh [backup|restore|list]"
    exit 1
    ;;
esac
