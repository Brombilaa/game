#!/usr/bin/env bash
# Gera o executável do jogo para Windows (build/windows/PactoCarmesim.exe, release, PCK embutido) e o zip para distribuir.
# Funciona no cloud (Linux) e no CI; é a mesma sequência do .github/workflows/build.yml.
#   tools/exportar_windows.sh            # exporta
#   tools/exportar_windows.sh --sem-testes
# Escolha de build (Léo delegou): release, sem símbolos de debug; é o menor e o mais rápido para abrir.
set -euo pipefail
cd "$(dirname "$0")/.."
V="4.3-stable"
bash tools/setup_godot_cloud.sh >/dev/null
TPL="$HOME/.local/share/godot/export_templates/4.3.stable"
if [ ! -f "$TPL/windows_release_x86_64.exe" ]; then
  mkdir -p "$TPL"
  curl -sSL -o /tmp/templates.tpz "https://github.com/godotengine/godot/releases/download/$V/Godot_v${V}_export_templates.tpz"
  unzip -q -j -o /tmp/templates.tpz templates/windows_release_x86_64.exe templates/version.txt -d "$TPL"
  rm -f /tmp/templates.tpz
fi
godot --headless --path . --import >/dev/null 2>&1 || true
if [ "${1:-}" != "--sem-testes" ]; then
  for t in tests/test_*.gd; do godot --headless --path . -s "$t" >/tmp/teste.log 2>&1 || { echo "FALHOU: $t"; tail -20 /tmp/teste.log; exit 1; }; done
fi
mkdir -p build/windows
godot --headless --path . --export-release "Windows Desktop" build/windows/PactoCarmesim.exe
test -f build/windows/PactoCarmesim.exe
(cd build/windows && rm -f ../../PactoCarmesim-windows.zip && zip -q ../../PactoCarmesim-windows.zip PactoCarmesim.exe)
ls -la build/windows/PactoCarmesim.exe PactoCarmesim-windows.zip
