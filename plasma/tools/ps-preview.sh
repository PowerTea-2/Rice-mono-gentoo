#!/usr/bin/env bash
# Render the MonoSlate Plasma Style on mock panels and popups, offscreen.
# Development aid only (not needed to install the theme).
#
# Needs: Qt 6 development files (Gui, Svg), cmake and a C++ compiler.
#
#   plasma/tools/ps-preview.sh out.png
set -Eeuo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUT="${1:?usage: ps-preview.sh out.png}"
BUILD="${XDG_CACHE_HOME:-$HOME/.cache}/mono-slate/ps-preview"

cmake -S "$HERE/ps-preview" -B "$BUILD" -DCMAKE_BUILD_TYPE=Release -Wno-dev >/dev/null
cmake --build "$BUILD" -j"$(nproc)" >/dev/null
QT_QPA_PLATFORM=offscreen "$BUILD/ps-preview" "$HERE/../desktoptheme/MonoSlate" "$OUT"
echo "wrote $OUT"
