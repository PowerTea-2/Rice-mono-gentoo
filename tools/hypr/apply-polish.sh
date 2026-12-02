#!/usr/bin/env bash
# MONO SLATE — Hyprland polish module (opt-in).
#
# Links dotfiles/hypr/mono_slate/polish.lua into ~/.config/hypr/mono_slate/
# and adds `require("mono_slate.polish")` as the last line of hyprland.lua,
# so it overrides appearance/animations without editing those modules.
#   --check    show what would change      --revert   undo both
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
HYPR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
SRC="$REPO/dotfiles/hypr/mono_slate/polish.lua"
DST="$HYPR/mono_slate/polish.lua"
MAIN="$HYPR/hyprland.lua"
LINE='require("mono_slate.polish")'

[[ -f "$MAIN" ]] || { echo "not found: $MAIN" >&2; exit 1; }

case "${1:-}" in
--revert)
    if grep -qxF "$LINE" "$MAIN"; then
        cp -- "$MAIN" "$MAIN.bak-polish-revert"
        grep -vxF -e "$LINE" -e "-- MONO SLATE polish (tools/hypr/apply-polish.sh)" "$MAIN.bak-polish-revert" > "$MAIN"
        echo "removed require from $MAIN"
    fi
    [[ -L "$DST" ]] && rm -- "$DST" && echo "removed $DST"
    echo "Hyprland reloads on save; if not: hyprctl reload"
    exit 0 ;;
--check)
    [[ -L "$DST" ]] && echo "link: present" || echo "link: would create $DST -> $SRC"
    grep -qxF "$LINE" "$MAIN" && echo "require: present" || echo "require: would append to $MAIN"
    exit 0 ;;
esac

if [[ -e "$DST" && ! -L "$DST" ]]; then
    echo "refusing: $DST exists and isn't our link" >&2
    exit 1
fi
ln -sfn -- "$SRC" "$DST"
echo "linked $DST"

if ! grep -qxF "$LINE" "$MAIN"; then
    printf '\n-- MONO SLATE polish (tools/hypr/apply-polish.sh)\n%s\n' "$LINE" >> "$MAIN"
    echo "appended require to $MAIN"
fi

echo "Hyprland reloads the config on save; if not: hyprctl reload"
echo "Errors (if any) appear in a red bar at the top and in: hyprctl configerrors"
