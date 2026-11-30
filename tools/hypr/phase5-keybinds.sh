#!/usr/bin/env bash
# MONO SLATE — Phase 5 keybind migration (opt-in).
#
# Points Super + M at mono-slate-session (native session menu, wlogout
# fallback). Only that exec target changes. Backup first; --revert restores.
#
#   tools/hypr/phase5-keybinds.sh            apply
#   tools/hypr/phase5-keybinds.sh --check    show what would change
#   tools/hypr/phase5-keybinds.sh --revert   restore the backup
set -Eeuo pipefail

FILE="${KEYBINDS:-${XDG_CONFIG_HOME:-$HOME/.config}/hypr/mono_slate/keybinds.lua}"
BACKUP="$FILE.bak-phase5"

[[ -f "$FILE" ]] || { echo "not found: $FILE" >&2; exit 1; }

if [[ "${1:-}" == "--revert" ]]; then
    [[ -f "$BACKUP" ]] || { echo "no backup at $BACKUP" >&2; exit 1; }
    mv -- "$BACKUP" "$FILE"
    echo "restored $FILE"
    exit 0
fi

new="$(sed -e 's|"/.local/bin/mono-slate/session-menu"|"/.local/bin/mono-slate-session"|' "$FILE")"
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
