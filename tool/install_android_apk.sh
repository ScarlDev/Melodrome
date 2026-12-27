#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
APK_SRC="${PROJECT_ROOT}/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk"
DEST_DIR="${HOME}/Descargas"
APK_DEST="${DEST_DIR}/Melodrome-arm64-release.apk"

if [[ ! -f "${APK_SRC}" ]]; then
  echo "Error: No se encontró el APK compilado en ${APK_SRC}"
  echo "Ejecuta primero: flutter build apk --release --target-platform android-arm64 --split-per-abi"
  exit 1
fi

mkdir -p "${DEST_DIR}"
cp -f "${APK_SRC}" "${APK_DEST}"
echo "APK listo para enviar a Android:"
echo "  • ${APK_DEST} ($(du -h "${APK_DEST}" | cut -f1))"

if command -v adb >/dev/null 2>&1; then
  DEVICES="$(adb devices | awk 'NR>1 && $2=="device" {print $1}')"
  if [[ -n "${DEVICES}" ]]; then
    echo "Dispositivo Android detectado por ADB, instalando automáticamente..."
    adb install -r "${APK_DEST}"
  else
    echo "Nota: no hay dispositivo conectado por ADB. Puedes enviarlo por KDE Connect o USB."
  fi
fi
