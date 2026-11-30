#!/usr/bin/env bash
# MONO SLATE — Phase 6: start MONO SLATE at login (opt-in).
#
# Edits ~/.config/hypr/mono_slate/autostart.lua:
#   waybar line   -> mono-slate-shell autostart (falls back to Waybar + SwayNC
#                    by itself if the shell can't start)
#   swaync line   -> commented out (the shell owns notifications; autostart
#                    still starts SwayNC if you've handed them back to it)
#   start-osd     -> commented out (SwayOSD isn't installed; the shell has an OSD)
# The original lines stay in the file as comments. Wallpaper, clipboard, idle,
# polkit, nm-applet and blueman lines are untouched.
#
#   tools/hypr/phase6-autostart.sh            apply
#   tools/hypr/phase6-autostart.sh --check    show what would change
#   tools/hypr/phase6-autostart.sh --revert   restore the backup
set -Eeuo pipefail

HYPR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/mono_slate"
FILE="${AUTOSTART:-$HYPR/autostart.lua}"
KEYBINDS="${KEYBINDS:-$HYPR/keybinds.lua}"
BACKUP="$FILE.bak-phase6"
MARK="-- (mono-slate phase 6)"

[[ -f "$FILE" ]] || { echo "not found: $FILE" >&2; exit 1; }

if [[ "${1:-}" == "--revert" ]]; then
    [[ -f "$BACKUP" ]] || { echo "no backup at $BACKUP" >&2; exit 1; }
    mv -- "$BACKUP" "$FILE"
    echo "restored $FILE"
    echo "Waybar/SwayNC start at the next login. Right now: ~/.local/bin/mono-slate-shell use-waybar"
    exit 0
fi

# Prerequisites: earlier phases' keybinds, so nothing calls removed daemons.
warn=0
if [[ -f "$KEYBINDS" ]] && grep -q 'swayosd-client\|swaync-client' "$KEYBINDS"; then
    echo "note: keybinds still call swayosd-client/swaync-client; run tools/hypr/phase4-keybinds.sh first"
    warn=1
fi
[[ -x "$HOME/.local/bin/mono-slate-shell" ]] || { echo "note: ~/.local/bin/mono-slate-shell missing; run install.sh"; warn=1; }

new="$(awk -v mark="$MARK" '
    /^[[:space:]]*--/ { print; next }
    /hl\.exec_cmd\("pgrep -x waybar[^"]*\|\| waybar"\)/ {
        match($0, /^[[:space:]]*/); ind = substr($0, 1, RLENGTH)
        print ind mark " " substr($0, RLENGTH + 1)
        print ind "hl.exec_cmd(home .. \"/.local/bin/mono-slate-shell autostart\")"
        next
    }
    /hl\.exec_cmd\("pgrep -x swaync[^"]*\|\| swaync"\)/ ||
    /hl\.exec_cmd\(home \.\. "\/\.local\/bin\/mono-slate\/start-osd"\)/ {
        match($0, /^[[:space:]]*/); ind = substr($0, 1, RLENGTH)
        print ind mark " " substr($0, RLENGTH + 1)
        next
    }
    { print }
' "$FILE")"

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
echo "Takes effect at the next login. Log: ~/.local/state/mono-slate/autostart.log"
((warn)) && echo "(see notes above)"
exit 0
