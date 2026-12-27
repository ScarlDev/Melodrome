#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
BUNDLE_DIR="${PROJECT_ROOT}/build/linux/x64/release/bundle"
ICONS_SRC="${PROJECT_ROOT}/packaging/icons"
APP_ID="dev.houseoconnection.melodrome"

if [[ ! -x "${BUNDLE_DIR}/melodrome" ]]; then
  echo "Error: No se encontró el binario compilado en ${BUNDLE_DIR}/melodrome"
  echo "Ejecuta primero: flutter build linux --release"
  exit 1
fi

INSTALL_DIR="${HOME}/.local/opt/melodrome"
BIN_LINK="${HOME}/.local/bin/melodrome"
DESKTOP_DIR="${HOME}/.local/share/applications"
HICOLOR_DIR="${HOME}/.local/share/icons/hicolor"

echo "Instalando Melodrome en ${INSTALL_DIR} ..."
rm -rf "${INSTALL_DIR}"
mkdir -p "${INSTALL_DIR}" "${HOME}/.local/bin" "${DESKTOP_DIR}"
cp -a "${BUNDLE_DIR}/." "${INSTALL_DIR}/"
ln -sf "${INSTALL_DIR}/melodrome" "${BIN_LINK}"

# Instalar iconos en el tema hicolor (SVG escalable + PNGs multi-resolución)
mkdir -p "${HICOLOR_DIR}/scalable/apps"
cp -f "${ICONS_SRC}/${APP_ID}.svg" "${HICOLOR_DIR}/scalable/apps/${APP_ID}.svg"

for sz in 48 64 128 256 512; do
  mkdir -p "${HICOLOR_DIR}/${sz}x${sz}/apps"
  cp -f "${ICONS_SRC}/melodrome_${sz}.png" \
    "${HICOLOR_DIR}/${sz}x${sz}/apps/${APP_ID}.png"
done

sed "s|^Exec=melodrome$|Exec=${INSTALL_DIR}/melodrome|" \
  "${PROJECT_ROOT}/packaging/${APP_ID}.desktop" \
  > "${DESKTOP_DIR}/${APP_ID}.desktop"

# Refrescar cachés de escritorio (GTK + KDE Plasma 6)
gtk-update-icon-cache -f -t "${HICOLOR_DIR}" 2>/dev/null || true
update-desktop-database "${DESKTOP_DIR}" 2>/dev/null || true
kbuildsycoca6 2>/dev/null || true

echo "Melodrome instalado correctamente con su icono nativo:"
echo "  • Ejecutable: ${BIN_LINK}"
echo "  • Iconos:     ${HICOLOR_DIR}/{scalable,48x48..512x512}/apps/${APP_ID}.*"
echo "  • Lanzador:   ${DESKTOP_DIR}/${APP_ID}.desktop"
