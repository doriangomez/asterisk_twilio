#!/usr/bin/env bash
# =============================================================================
# install-asterisk.sh — Instalación de Asterisk 20 LTS en Ubuntu 22.04/24.04
# =============================================================================
# Uso: sudo bash install-asterisk.sh
#
# Instala Asterisk 20 LTS (versión de soporte extendido) con módulos PJSIP.
# Se compila desde código fuente para incluir todos los módulos necesarios.
#
# Tiempo estimado: 10-20 minutos (depende del hardware)
# Requisitos mínimos: 2 vCPU, 2 GB RAM, 20 GB disco
# =============================================================================

set -euo pipefail

ASTERISK_VERSION="20"      # LTS. Cambiar a "21" para la rama más reciente.
ASTERISK_FULL_VERSION=""   # Se detectará automáticamente desde el tarball

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
ok()   { echo -e "${GREEN}[OK]${NC} $*"; }
info() { echo -e "${YELLOW}[>>]${NC} $*"; }
err()  { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

[[ $EUID -ne 0 ]] && err "Ejecutar como root: sudo bash install-asterisk.sh"

echo "=============================================="
echo " Instalando Asterisk ${ASTERISK_VERSION} LTS"
echo "=============================================="

# ---------------------------------------------------------------------------
# 1. Actualizar sistema e instalar dependencias base
# ---------------------------------------------------------------------------
info "Actualizando sistema..."
apt-get update -qq
apt-get upgrade -y -qq

info "Instalando dependencias de compilación..."
apt-get install -y -qq \
  build-essential \
  wget \
  curl \
  git \
  subversion \
  pkg-config \
  autoconf \
  automake \
  libtool \
  uuid-dev \
  libjansson-dev \
  libxml2-dev \
  libncurses5-dev \
  libsqlite3-dev \
  libssl-dev \
  libsrtp2-dev \
  libedit-dev \
  libspandsp-dev \
  libopus-dev \
  libopusfile-dev \
  sox \
  mpg123 \
  libasound2-dev \
  libcurl4-openssl-dev \
  libnewt-dev \
  libpopt-dev \
  libunbound-dev \
  liburiparser-dev \
  unixodbc \
  unixodbc-dev \
  libiksemel-dev \
  libical-dev \
  libresample1-dev \
  doxygen \
  graphviz \
  zlib1g-dev \
  bison \
  flex \
  python3-dev \
  python3-pip \
  snmpd \
  libsnmp-dev \
  libneon27-dev \
  libgmime-3.0-dev

ok "Dependencias instaladas"

# ---------------------------------------------------------------------------
# 2. Descargar Asterisk
# ---------------------------------------------------------------------------
info "Descargando Asterisk ${ASTERISK_VERSION}..."
cd /usr/src

# Descargar el release más reciente de la rama LTS
wget -q "https://downloads.asterisk.org/pub/telephony/asterisk/asterisk-${ASTERISK_VERSION}-current.tar.gz" \
  -O "asterisk-${ASTERISK_VERSION}-current.tar.gz"

tar -xzf "asterisk-${ASTERISK_VERSION}-current.tar.gz"

# Encontrar el directorio extraído
ASTERISK_DIR=$(ls -d asterisk-${ASTERISK_VERSION}.* | head -1)
ASTERISK_FULL_VERSION=$(echo "${ASTERISK_DIR}" | sed 's/asterisk-//')
ok "Descargado: ${ASTERISK_DIR}"

cd "${ASTERISK_DIR}"

# ---------------------------------------------------------------------------
# 3. Instalar módulos de audio adicionales (MP3, etc.)
# ---------------------------------------------------------------------------
info "Instalando módulos adicionales de audio..."
contrib/scripts/install_prereq install 2>/dev/null || true
contrib/scripts/get_mp3_source.sh 2>/dev/null || true

# ---------------------------------------------------------------------------
# 4. Configurar compilación
# ---------------------------------------------------------------------------
info "Ejecutando ./configure..."
./configure \
  --with-pjproject-bundled \
  --with-jansson-bundled \
  --disable-xmldoc \
  2>&1 | tail -5

# ---------------------------------------------------------------------------
# 5. Seleccionar módulos
# ---------------------------------------------------------------------------
info "Seleccionando módulos (menuselect)..."
make menuselect.makeopts 2>/dev/null

# Habilitar módulos críticos para PJSIP + Twilio
menuselect/menuselect \
  --enable chan_pjsip \
  --enable res_pjsip \
  --enable res_pjsip_session \
  --enable res_pjsip_authenticator_digest \
  --enable res_pjsip_endpoint_identifier_ip \
  --enable res_pjsip_endpoint_identifier_user \
  --enable res_pjsip_endpoint_identifier_anonymous \
  --enable res_pjsip_nat \
  --enable res_pjsip_outbound_registration \
  --enable res_pjsip_registrar \
  --enable res_pjsip_caller_id \
  --enable res_pjsip_dtmf_info \
  --enable res_pjsip_rfc3326 \
  --enable res_pjsip_t38 \
  --enable res_rtp_asterisk \
  --enable codec_ulaw \
  --enable codec_alaw \
  --enable codec_g729 \
  --enable app_dial \
  --enable app_voicemail \
  --enable app_playback \
  --enable app_record \
  --enable app_echo \
  --enable app_queue \
  --enable app_confbridge \
  --enable app_meetme \
  --enable pbx_config \
  --enable func_callerid \
  --enable func_channel \
  --enable func_strings \
  --enable func_math \
  --enable res_musiconhold \
  --enable res_timing_timerfd \
  --enable CORE-SOUNDS-EN-ULAW \
  --enable CORE-SOUNDS-EN-ALAW \
  --enable EXTRA-SOUNDS-EN-ULAW \
  --enable MOH-OPSOUND-ULAW \
  menuselect.makeopts 2>/dev/null || true

ok "Módulos seleccionados"

# ---------------------------------------------------------------------------
# 6. Compilar e instalar
# ---------------------------------------------------------------------------
NCPUS=$(nproc)
info "Compilando con ${NCPUS} núcleos (esto puede tardar varios minutos)..."
make -j"${NCPUS}" 2>&1 | tail -3

info "Instalando Asterisk..."
make install 2>&1 | tail -3
make install-logrotate 2>/dev/null || true

info "Instalando archivos de configuración de ejemplo..."
make samples 2>&1 | tail -3

ok "Asterisk ${ASTERISK_FULL_VERSION} instalado"

# ---------------------------------------------------------------------------
# 7. Crear usuario asterisk y ajustar permisos
# ---------------------------------------------------------------------------
info "Configurando usuario del sistema 'asterisk'..."
if ! id asterisk &>/dev/null; then
  useradd -r -s /sbin/nologin -d /var/lib/asterisk asterisk
fi

chown -R asterisk:asterisk \
  /etc/asterisk \
  /var/lib/asterisk \
  /var/log/asterisk \
  /var/run/asterisk \
  /var/spool/asterisk \
  /usr/lib/asterisk

# Ajustar asterisk.conf para correr como usuario asterisk
if [[ -f /etc/asterisk/asterisk.conf ]]; then
  sed -i 's/^;\(runuser\s*=\s*asterisk\)/\1/' /etc/asterisk/asterisk.conf
  sed -i 's/^;\(rungroup\s*=\s*asterisk\)/\1/' /etc/asterisk/asterisk.conf
fi

# ---------------------------------------------------------------------------
# 8. Configurar servicio systemd
# ---------------------------------------------------------------------------
info "Configurando servicio systemd..."
make config 2>/dev/null || true
ldconfig

# Copiar el unit file si no existe
if [[ ! -f /etc/systemd/system/asterisk.service ]]; then
  cat > /etc/systemd/system/asterisk.service << 'UNIT'
[Unit]
Description=Asterisk PBX and telephony daemon
Documentation=https://www.asterisk.org
After=network.target network-online.target
Wants=network-online.target

[Service]
Type=forking
PIDFile=/var/run/asterisk/asterisk.pid
EnvironmentFile=-/etc/default/asterisk
ExecStart=/usr/sbin/asterisk -f -U asterisk -G asterisk -vvvg -c
ExecReload=/usr/sbin/asterisk -rx "core reload"
Restart=on-failure
RestartSec=10
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
UNIT
fi

systemctl daemon-reload
systemctl enable asterisk
ok "Servicio asterisk habilitado en systemd"

# ---------------------------------------------------------------------------
# 9. Backup de configuraciones por defecto
# ---------------------------------------------------------------------------
info "Haciendo backup de configuraciones de ejemplo..."
cp -r /etc/asterisk /etc/asterisk.sample.bak
ok "Backup en /etc/asterisk.sample.bak"

# ---------------------------------------------------------------------------
# 10. Verificación
# ---------------------------------------------------------------------------
info "Verificando instalación..."
INSTALLED_VER=$(asterisk -V 2>/dev/null | head -1 || echo "no verificado")
ok "Instalado: ${INSTALLED_VER}"

echo ""
echo "=============================================="
echo " Instalación completada exitosamente"
echo "=============================================="
echo ""
echo "PRÓXIMOS PASOS:"
echo "  1. Copiar archivos de configuración:"
echo "     sudo cp asterisk/pjsip.conf /etc/asterisk/pjsip.conf"
echo "     sudo cp asterisk/rtp.conf /etc/asterisk/rtp.conf"
echo "     sudo cp asterisk/extensions.conf /etc/asterisk/extensions.conf"
echo ""
echo "  2. Editar variables en cada archivo (YOUR_PUBLIC_IP, YOUR_TRUNK_DOMAIN, etc.)"
echo ""
echo "  3. Iniciar Asterisk:"
echo "     sudo systemctl start asterisk"
echo ""
echo "  4. Verificar:"
echo "     sudo bash scripts/validate.sh"
echo ""
echo "  5. Ver consola:"
echo "     sudo asterisk -rvvv"
