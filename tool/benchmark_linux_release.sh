#!/usr/bin/env bash
set -euo pipefail

BUNDLE_DIR="/home/verdamen/Proyectos/Melodrome/build/linux/x64/release/bundle"
BIN="${BUNDLE_DIR}/melodrome"

if [[ ! -x "${BIN}" ]]; then
  echo "No existe ${BIN}"
  exit 1
fi

echo "=== Tamaño del bundle Linux x86_64 (--release) ==="
du -sh "${BUNDLE_DIR}"
ls -lh "${BIN}" "${BUNDLE_DIR}/lib/"

echo ""
echo "=== Lanzando Melodrome (--release) en sesión Wayland para medir RAM y CPU ==="
"${BIN}" >/dev/null 2>&1 &
APP_PID=$!

# Esperar 4 segundos a que GTK/Wayland, Flutter Engine AOT y plugins inicialicen y rendericen
sleep 4

if ! kill -0 "${APP_PID}" 2>/dev/null; then
  echo "Error: el proceso terminó prematuramente."
  exit 1
fi

echo "PID activo: ${APP_PID}"
echo "--- Métricas /proc/${APP_PID}/smaps_rollup (PSS = huella real proporcional en RAM) ---"
grep -E "^(Rss|Pss|Pss_Anon|Pss_File|Pss_Shmem|Shared_Clean|Private_Clean|Private_Dirty):" "/proc/${APP_PID}/smaps_rollup"

echo "--- Hilos y pico de memoria (/proc/${APP_PID}/status) ---"
grep -E "^(Name|State|VmPeak|VmRSS|RssAnon|RssFile|RssShmem|Threads):" "/proc/${APP_PID}/status"

echo "--- Uso de CPU en reposo tras arranque (ps) ---"
ps -p "${APP_PID}" -o pid,pcpu,pmem,rss,vsz,comm

kill "${APP_PID}" 2>/dev/null || true
wait "${APP_PID}" 2>/dev/null || true
echo "=== Medición finalizada limpiamente ==="
