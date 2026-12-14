#!/usr/bin/env bash
# MONO SLATE for Plasma: launcher and window switcher.
#
#   launcher  KRunner, centred on the screen like the MONO SLATE launcher,
#             opens on a tap of Meta (Super). The Application Launcher keeps
#             Alt+F1 and the button on the bar.
#   switcher  Alt+Tab and Alt+` show the MONO SLATE window switcher: window
#             thumbnails on a card, with a dot strip like the bar's.
#
# Run it inside the Plasma session. Before changing anything it saves the
# settings and shortcuts it changes, and copies of kwinrc and krunnerrc, to
# ~/.local/state/mono-slate/plasma-backups/menus-<timestamp>/. Undo puts back
# only those settings, so anything else changed in the meantime stays.
#
#   plasma/menus.sh            apply
#   plasma/menus.sh --check    show what would change, change nothing
#   plasma/menus.sh --revert   undo the last run (repeat to step further back)
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PLASMA="$REPO/plasma"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
BACKUPS="${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate/plasma-backups"
STAMP="$(date +%Y%m%d-%H%M%S)"

MODE=apply
case "${1:-}" in
    --check) MODE=check ;;
    --revert) MODE=revert ;;
    "") ;;
    *) echo "usage: plasma/menus.sh [--check|--revert]"; exit 2 ;;
esac

say() { printf '%s\n' "$*"; }

KWINRC="$CONFIG_HOME/kwinrc"
KRUNNERRC="$CONFIG_HOME/krunnerrc"
SWITCHER_ID=org.monoslate.switcher
SWITCHER_SRC="$PLASMA/kwin/tabbox/$SWITCHER_ID"
SWITCHER_DST="$DATA_HOME/kwin/tabbox/$SWITCHER_ID"

mapfile -t SWITCHER_FILES < <(cd "$SWITCHER_SRC" && find . -type f | sed 's#^\./##' | sort)
TOUCHED=()
for f in "${SWITCHER_FILES[@]}"; do TOUCHED+=("$SWITCHER_DST/$f"); done

# Settings it changes: file|group|key.
SETTINGS=(
    "kwinrc|TabBox|LayoutName"
    "kwinrc|TabBoxAlternative|LayoutName"
    "krunnerrc|General|FreeFloating"
)
UNSET=$'\x01unset'

# Global shortcuts: [component, action, component name, action name]. The
# names only label the action; kglobalaccel finds it by the first two.
LAUNCHER=(plasmashell "activate application launcher" plasmashell "Activate Application Launcher")
KRUNNER=(org.kde.krunner.desktop _launch KRunner "Launch KRunner")

# ── D-Bus helpers ────────────────────────────────────────────────────────
has_name() {
    dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus.NameHasOwner "string:$1" 2>/dev/null | grep -q 'boolean true'
}

kga() {
    dbus-send --session --print-reply --dest=org.kde.kglobalaccel /kglobalaccel "org.kde.KGlobalAccel.$1" "${@:2}"
}

action_id() { local IFS=,; printf 'array:string:%s' "$*"; }

# keys_of ACTION…: the action's keys as Qt key codes, comma-separated.
keys_of() {
    kga shortcut "$(action_id "$@")" 2>/dev/null | grep -o 'int32 -\?[0-9]\+' | awk '{print $2}' | paste -sd, - || true
}

# set_keys LIST ACTION…: replace the action's keys (LIST must not be empty).
set_keys() {
    local list="$1"
    shift
    kga setForeignShortcut "$(action_id "$@")" "array:int32:$list" >/dev/null
}

# Meta on its own, however it was stored: Key_Meta, the Meta modifier, or
# both; Super_L likewise.
is_meta() {
    case "$1" in 16777250 | 268435456 | 285212706 | 16777299 | 285212755) return 0 ;; esac
    return 1
}
meta_in() {
    local k
    for k in ${1//,/ }; do is_meta "$k" && { echo "$k"; return 0; }; done
    return 0
}
without() {
    local k out=()
    for k in ${1//,/ }; do [[ $k == "$2" ]] || out+=("$k"); done
    local IFS=,
    echo "${out[*]}"
}

# Readable key names for --check.
key_name() {
    local v=$1 mods="" key name
    ((v & 0x10000000)) && mods+="Meta+"
    ((v & 0x04000000)) && mods+="Ctrl+"
    ((v & 0x08000000)) && mods+="Alt+"
    ((v & 0x02000000)) && mods+="Shift+"
    key=$((v & 0x01ffffff))
    if is_meta "$v"; then name=Meta; mods=""
    elif ((key == 0x20)); then name=Space
    elif ((key >= 0x01000030 && key <= 0x01000052)); then name="F$((key - 0x01000030 + 1))"
    elif ((key == 0x010000b7)); then name=Search
    elif ((key > 0x20 && key < 0x7f)); then name="$(printf '%b' "\\x$(printf '%x' "$key")")"
    else name="$(printf '0x%x' "$key")"
    fi
    printf '%s%s' "$mods" "$name"
}
key_names() {
    local k out=()
    for k in ${1//,/ }; do out+=("$(key_name "$k")"); done
    local IFS=" "
    echo "${out[*]:-none}"
}

# read_setting FILE GROUP KEY: the value, or $UNSET.
read_setting() {
    kreadconfig6 --file "$1" --group "$2" --key "$3" --default "$UNSET" 2>/dev/null || printf '%s' "$UNSET"
}

kwin_reconfigure() {
    dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure >/dev/null 2>&1 \
        || dbus-send --session --type=signal /KWin org.kde.KWin.reloadConfig >/dev/null 2>&1 || true
}

# ── Revert ───────────────────────────────────────────────────────────────
if [[ $MODE == revert ]]; then
    last="$(find "$BACKUPS" -mindepth 1 -maxdepth 1 -type d -name 'menus-2*' 2>/dev/null | sort | tail -1)"
    [[ -n "$last" && -f "$last/manifest" ]] || { say "No launcher/switcher backup found in $BACKUPS."; exit 1; }
    say "Restoring $last"
    while IFS='|' read -r state path; do
        if [[ $state == present ]]; then
            install -Dm644 -- "$last/files$path" "$path"
            say "restored $path"
        elif [[ -e "$path" ]]; then
            rm -f -- "$path"
            say "removed  $path"
        fi
    done < "$last/manifest"
    [[ -d "$SWITCHER_DST" ]] && find "$SWITCHER_DST" -depth -type d -empty -delete
    if [[ -f "$last/settings" ]]; then
        while IFS='|' read -r file group key value; do
            if [[ $value == "$UNSET" ]]; then
                kwriteconfig6 --file "$file" --group "$group" --key "$key" --notify --delete
                say "restored $file [$group] $key (unset)"
            else
                kwriteconfig6 --file "$file" --group "$group" --key "$key" --notify "$value"
                say "restored $file [$group] $key=$value"
            fi
        done < "$last/settings"
    fi
    # KRunner first, so Meta is free again before the launcher takes it back.
    if [[ -f "$last/shortcuts" ]]; then
        for which in krunner launcher; do
            list="$(sed -n "s/^$which|//p" "$last/shortcuts")"
            if [[ -z "$list" ]]; then
                say "skipped  $which shortcut (it had no keys)"
                continue
            fi
            if [[ $which == krunner ]]; then set_keys "$list" "${KRUNNER[@]}"; else set_keys "$list" "${LAUNCHER[@]}"; fi
            say "restored $which shortcut: $(key_names "$list")"
        done
    fi
    kwin_reconfigure
    mv -- "$last" "$BACKUPS/reverted-$(basename "$last")"
    left="$(find "$BACKUPS" -mindepth 1 -maxdepth 1 -type d -name 'menus-2*' | wc -l)"
    ((left)) && say "$left earlier run(s) left; run --revert again to step further back."
    say "Done."
    exit 0
fi

# ── Preflight ────────────────────────────────────────────────────────────
python3 "$PLASMA/tools/gen-plasmoids.py" --check >/dev/null || {
    say "error: generated files are stale. Run: python3 plasma/tools/gen-plasmoids.py"
    exit 1
}
for cmd in dbus-send kwriteconfig6 kreadconfig6 krunner; do
    command -v "$cmd" >/dev/null 2>&1 || { say "error: $cmd not found."; exit 1; }
done
if ! has_name org.kde.KWin || ! has_name org.kde.kglobalaccel; then
    say "error: KWin isn't reachable over D-Bus. Run this inside the Plasma session."
    exit 1
fi

launcher_keys="$(keys_of "${LAUNCHER[@]}")"
krunner_keys="$(keys_of "${KRUNNER[@]}")"
meta="$(meta_in "$launcher_keys")"
krunner_meta="$(meta_in "$krunner_keys")"
layout_now="$(read_setting kwinrc TabBox LayoutName)"
[[ $layout_now == "$UNSET" ]] && layout_now=thumbnail_grid
floating_now="$(read_setting krunnerrc General FreeFloating)"
[[ $floating_now == "$UNSET" ]] && floating_now=false

# What happens to Meta: move (from the launcher), already (KRunner has it),
# or a reason it's left alone.
if [[ -n "$krunner_meta" ]]; then
    meta_plan=already
elif [[ -z "$krunner_keys" ]]; then
    meta_plan="KRunner's shortcut wasn't found"
elif [[ -z "$meta" ]]; then
    meta_plan="Meta isn't on the Application Launcher (changed in System Settings?)"
elif [[ -z "$(without "$launcher_keys" "$meta")" ]]; then
    meta_plan="Meta is the Application Launcher's only shortcut"
else
    meta_plan=move
fi

# ── Check ────────────────────────────────────────────────────────────────
if [[ $MODE == check ]]; then
    say "Would back up to $BACKUPS/menus-$STAMP:"
    say "  the switcher, KRunner and shortcut settings it changes"
    say "  copies of kwinrc and krunnerrc"
    say "Would install ${#SWITCHER_FILES[@]} switcher files in $SWITCHER_DST"
    say ""
    say "window switcher  $layout_now -> $SWITCHER_ID (Alt+Tab and Alt+\`)"
    say "KRunner          FreeFloating $floating_now -> true (centred)"
    say "Application Launcher keys  $(key_names "$launcher_keys")"
    say "KRunner keys               $(key_names "$krunner_keys")"
    case $meta_plan in
        move) say "Meta  Application Launcher -> KRunner (Alt+F1 and the bar button keep the launcher)" ;;
        already) say "Meta  already opens KRunner" ;;
        *) say "Meta  left alone: $meta_plan" ;;
    esac
    exit 0
fi

# ── Apply ────────────────────────────────────────────────────────────────
backup="$BACKUPS/menus-$STAMP"
mkdir -p "$backup/files"
: > "$backup/manifest"
for p in "${TOUCHED[@]}"; do
    if [[ -e "$p" ]]; then
        install -Dm644 -- "$p" "$backup/files$p"
        echo "present|$p" >> "$backup/manifest"
    else
        echo "absent|$p" >> "$backup/manifest"
    fi
done
: > "$backup/settings"
for entry in "${SETTINGS[@]}"; do
    IFS='|' read -r file group key <<<"$entry"
    printf '%s|%s|%s|%s\n' "$file" "$group" "$key" "$(read_setting "$file" "$group" "$key")" >> "$backup/settings"
done
for p in "$KWINRC" "$KRUNNERRC"; do
    [[ -e "$p" ]] && install -Dm644 -- "$p" "$backup/copies/$(basename -- "$p")"
done
printf 'launcher|%s\nkrunner|%s\n' "$launcher_keys" "$krunner_keys" > "$backup/shortcuts"
say "backup   $backup"

for f in "${SWITCHER_FILES[@]}"; do
    install -Dm644 "$SWITCHER_SRC/$f" "$SWITCHER_DST/$f"
done
for group in TabBox TabBoxAlternative; do
    kwriteconfig6 --file kwinrc --group "$group" --key LayoutName "$SWITCHER_ID"
done
kwin_reconfigure
say "switcher $SWITCHER_ID (Alt+Tab, Alt+\`)"

kwriteconfig6 --file krunnerrc --group General --key FreeFloating --notify true
say "krunner  centred"

case $meta_plan in
    move)
        # Free Meta first: kglobalaccel won't give one key to two actions.
        set_keys "$(without "$launcher_keys" "$meta")" "${LAUNCHER[@]}"
        set_keys "$krunner_keys,$meta" "${KRUNNER[@]}"
        if [[ -n "$(meta_in "$(keys_of "${KRUNNER[@]}")")" ]]; then
            say "meta     opens KRunner (Application Launcher: $(key_names "$(keys_of "${LAUNCHER[@]}")"))"
        else
            set_keys "$launcher_keys" "${LAUNCHER[@]}"
            say "warning: kglobalaccel didn't take Meta for KRunner; the Application Launcher keeps it."
        fi
        ;;
    already) say "meta     already opens KRunner" ;;
    *) say "warning: Meta left alone: $meta_plan." ;;
esac

say ""
say "Done. Undo: plasma/menus.sh --revert"
