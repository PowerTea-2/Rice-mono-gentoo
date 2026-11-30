#!/usr/bin/env bash
# MONO SLATE — Phase 4 keybind migration (opt-in).
#
# Rewrites only these exec targets in ~/.config/hypr/mono_slate/keybinds.lua:
#   swayosd-client --output-volume +5 / -5 / mute-toggle  -> mono-slate-media volume-*
#   swayosd-client --input-volume mute-toggle             -> mono-slate-media mic-mute
#   swayosd-client --playerctl play-pause / next / prev   -> mono-slate-media …
#   swaync-client -t / -d                                 -> mono-slate-notify toggle / dnd
# Keys stay the same. A backup is written first; --revert restores it.
#
#   tools/hypr/phase4-keybinds.sh            apply
#   tools/hypr/phase4-keybinds.sh --check    show what would change
#   tools/hypr/phase4-keybinds.sh --revert   restore the backup
set -Eeuo pipefail

FILE="${KEYBINDS:-${XDG_CONFIG_HOME:-$HOME/.config}/hypr/mono_slate/keybinds.lua}"
BACKUP="$FILE.bak-phase4"
B='os.getenv("HOME") .. "/.local/bin'

[[ -f "$FILE" ]] || { echo "not found: $FILE" >&2; exit 1; }

if [[ "${1:-}" == "--revert" ]]; then
    [[ -f "$BACKUP" ]] || { echo "no backup at $BACKUP" >&2; exit 1; }
    mv -- "$BACKUP" "$FILE"
    echo "restored $FILE"
    exit 0
fi

rewrite() {
    sed \
        -e "s|\"swayosd-client --output-volume +5\"|$B/mono-slate-media volume-up\"|" \
        -e "s|\"swayosd-client --output-volume -5\"|$B/mono-slate-media volume-down\"|" \
        -e "s|\"swayosd-client --output-volume mute-toggle\"|$B/mono-slate-media volume-mute\"|" \
        -e "s|\"swayosd-client --input-volume mute-toggle\"|$B/mono-slate-media mic-mute\"|" \
        -e "s|\"swayosd-client --playerctl play-pause\"|$B/mono-slate-media play-pause\"|" \
        -e "s|\"swayosd-client --playerctl next\"|$B/mono-slate-media next\"|" \
        -e "s|\"swayosd-client --playerctl prev\"|$B/mono-slate-media previous\"|" \
        -e "s|\"swaync-client -t\"|$B/mono-slate-notify toggle\"|" \
        -e "s|\"swaync-client -d\"|$B/mono-slate-notify dnd\"|" \
        "$1"
}

new="$(rewrite "$FILE")"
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
echo "Hyprland reloads the config on save; if not: hyprctl reload"
