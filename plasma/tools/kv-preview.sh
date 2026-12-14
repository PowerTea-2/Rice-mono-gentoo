#!/usr/bin/env bash
# Render the MonoSlate Kvantum theme on a Qt widget gallery, offscreen.
# Development aid only (not needed to install the theme).
#
# Needs: Qt 6 development files, cmake, a C++ compiler, and a Kvantum style
# plugin built against the same Qt (KVANTUM_PLUGIN=/path/to/libkvantum.so).
#
#   plasma/tools/kv-preview.sh out.png
set -Eeuo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUT="${1:?usage: kv-preview.sh out.png}"
PLUGIN="${KVANTUM_PLUGIN:?set KVANTUM_PLUGIN to libkvantum.so}"
BUILD="${XDG_CACHE_HOME:-$HOME/.cache}/mono-slate/kv-preview"

cmake -S "$HERE/kv-preview" -B "$BUILD" -DCMAKE_BUILD_TYPE=Release -Wno-dev >/dev/null
cmake --build "$BUILD" -j"$(nproc)" >/dev/null

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/plugins/styles" "$tmp/home/.config/Kvantum"
ln -s "$PLUGIN" "$tmp/plugins/styles/libkvantum.so"
cp -r "$HERE/../kvantum/MonoSlate" "$tmp/home/.config/Kvantum/"
echo "theme=MonoSlate" > "$tmp/home/.config/Kvantum/kvantum.kvconfig"

HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" QT_PLUGIN_PATH="$tmp/plugins" \
    QT_QPA_PLATFORM=offscreen QT_STYLE_OVERRIDE=kvantum \
    "$BUILD/kv-preview" "$OUT"
echo "wrote $OUT"
