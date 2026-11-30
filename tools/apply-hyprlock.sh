#!/usr/bin/env bash
# MONO SLATE — hyprlock theme (opt-in).
# Renders dotfiles/hypr/hyprlock.conf to ~/.config/hypr/hyprlock.conf
# (filling in your home directory) after a backup.
#   --check   show the diff     --revert   restore the backup
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/dotfiles/hypr/hyprlock.conf"
DST="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprlock.conf"
BACKUP="$DST.bak-mono-slate"

render() { sed -e "s|@HOME@|$HOME|g" -e "s|@REPO@|$REPO|g" "$SRC"; }

case "${1:-}" in
--check)
    diff "$DST" <(render) || true
    exit 0 ;;
--revert)
    [[ -e "$BACKUP" ]] || { echo "no backup at $BACKUP" >&2; exit 1; }
    mv -- "$BACKUP" "$DST"
    echo "restored $DST"
    exit 0 ;;
esac

if [[ -f "$DST" && "$(cat "$DST")" == "$(render)" ]]; then
    echo "already up to date"
    exit 0
fi
[[ -e "$DST" && ! -e "$BACKUP" ]] && cp -- "$DST" "$BACKUP"
render > "$DST"
echo "wrote $DST (backup: $BACKUP)"
echo "Test it: hyprlock   (unlock with your password)"
