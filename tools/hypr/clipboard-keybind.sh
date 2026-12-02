#!/usr/bin/env bash
# MONO SLATE — Clipboard keybind migration (opt-in).
#
# Points Super + V at mono-slate-clipboard (launcher clipboard mode, wofi
# picker fallback). Only that exec target changes. Backup first; --revert restores.
#
#   tools/hypr/clipboard-keybind.sh            apply
#   tools/hypr/clipboard-keybind.sh --check    show what would change
#   tools/hypr/clipboard-keybind.sh --revert   restore the backup
set -Eeuo pipefail

FILE="${KEYBINDS:-${XDG_CONFIG_HOME:-$HOME/.config}/hypr/mono_slate/keybinds.lua}"
BACKUP="$FILE.bak-clipboard"

[[ -f "$FILE" ]] || { echo "not found: $FILE" >&2; exit 1; }

if [[ "${1:-}" == "--revert" ]]; then
    [[ -f "$BACKUP" ]] || { echo "no backup at $BACKUP" >&2; exit 1; }
    mv -- "$BACKUP" "$FILE"
    echo "restored $FILE"
    exit 0
fi

new="$(sed -e 's|"/.local/bin/mono-slate/clipboard-picker"|"/.local/bin/mono-slate-clipboard"|' "$FILE")"
if [[ "$new" == "$(cat "$FILE")" ]]; then
    echo "nothing to change (already migrated?)"
    exit 0
fi

if [[ "${1:-}" == "--check" ]]; then
    diff <(cat "$FILE") <(printf '%s\n' "$new") || true
    exit 0
fi

[[ -f "$BACKUP" ]] || cp -- "$FILE" "$BACKUP"
printf '%s\n' "$new" > "$FILE"
echo "updated $FILE (backup: $BACKUP)"
