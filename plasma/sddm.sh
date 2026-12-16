#!/usr/bin/env bash
# MONO SLATE login screen for SDDM: the hyprlock design (sleeping Dot, Doto
# clock, dot-matrix row, the user in red, the password field).
#
# Installs plasma/sddm/mono-slate as /usr/share/sddm/themes/mono-slate and
# selects it in /etc/sddm.conf.d/kde_settings.conf, the file System Settings →
# Login Screen (SDDM) writes, so the theme can be changed back there too.
# The greeter runs as the sddm user, which can't see fonts in your home, so
# the fonts it needs (Doto, Space Mono, Symbols Nerd Font) are copied into the
# theme, with your ~/Pictures/nothing-dots.png as the background.
#
# It doesn't turn SDDM on. Try the theme from your session first:
#   sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/mono-slate
#
# Run it with sudo or doas from your own account (that's whose fonts and
# picture it copies). Backups go to /var/lib/mono-slate/backups/sddm-<timestamp>/.
#
#   sudo plasma/sddm.sh            install and select the theme
#   plasma/sddm.sh --check         show what would change, change nothing
#   sudo plasma/sddm.sh --revert   undo the last run (repeat to step further back)
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/plasma/sddm/mono-slate"
# DESTDIR: install under another root (the tests use it).
ROOT="${DESTDIR:-}"
THEME_ID=mono-slate
THEMES="$ROOT/usr/share/sddm/themes"
DST="$THEMES/$THEME_ID"
CONF_DIR="$ROOT/etc/sddm.conf.d"
CONF="$CONF_DIR/kde_settings.conf"
MAIN_CONF="$ROOT/etc/sddm.conf"
BACKUPS="$ROOT/var/lib/mono-slate/backups"
STAMP="$(date +%Y%m%d-%H%M%S)"
UNSET=$'\x01unset'

MODE=apply
case "${1:-}" in
    --check) MODE=check ;;
    --revert) MODE=revert ;;
    "") ;;
    *) echo "usage: plasma/sddm.sh [--check|--revert]"; exit 2 ;;
esac

say() { printf '%s\n' "$*"; }

if [[ $MODE != check && -z $ROOT && $EUID -ne 0 ]]; then
    say "error: run it as root: sudo plasma/sddm.sh${1:+ $1}"
    exit 1
fi

# The account it runs for: sudo/doas set these; plain root has neither.
TARGET_USER="${SUDO_USER:-${DOAS_USER:-}}"
[[ $MODE == check && -z $TARGET_USER && $EUID -ne 0 ]] && TARGET_USER="$(id -un)"
USER_HOME=""
if [[ -n $TARGET_USER && $TARGET_USER != root ]]; then
    USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
fi

# theme_in FILE: "=VALUE" when its [Theme] group has Current, else nothing.
theme_in() {
    [[ -f $1 ]] || return 0
    awk -F= '/^[[:space:]]*\[/ { g = $0; gsub(/[[:space:]]/, "", g) }
             g == "[Theme]" && $1 ~ /^[[:space:]]*Current[[:space:]]*$/ {
                 v = substr($0, index($0, "=") + 1); sub(/^[[:space:]]+/, "", v); sub(/[[:space:]]+$/, "", v); found = 1 }
             END { if (found) print "=" v }' "$1"
}

# Files SDDM reads after kde_settings.conf: later ones win.
later_configs() {
    local f
    if [[ -d $CONF_DIR ]]; then
        while IFS= read -r f; do
            [[ $(basename -- "$f") > kde_settings.conf ]] && printf '%s\n' "$f"
        done < <(find "$CONF_DIR" -mindepth 1 -maxdepth 1 -type f | sort)
    fi
    [[ -f $MAIN_CONF ]] && printf '%s\n' "$MAIN_CONF"
    return 0
}

# What overrides kde_settings.conf's [Theme] Current, as "file: Current=value".
overrides() {
    local f v
    while IFS= read -r f; do
        v="$(theme_in "$f")"
        [[ -n $v && ${v#=} != "$THEME_ID" ]] && printf '%s: Current=%s\n' "${f#"$ROOT"}" "${v#=}"
    done < <(later_configs)
    return 0
}

# kde_settings.conf's [Theme] Current, or $UNSET.
read_current() {
    local v
    v="$(theme_in "$CONF")"
    if [[ -n $v ]]; then printf '%s' "${v#=}"; else printf '%s' "$UNSET"; fi
}

set_current() {
    mkdir -p -- "$CONF_DIR"
    if [[ $1 == "$UNSET" ]]; then
        kwriteconfig6 --file "$CONF" --group Theme --key Current --delete
        # Created by the run being undone and nothing else in it: remove it.
        [[ -f $CONF && -z "$(tr -d '[:space:]' < "$CONF")" ]] && rm -f -- "$CONF"
    else
        kwriteconfig6 --file "$CONF" --group Theme --key Current "$1"
    fi
    return 0
}

# font_file PATTERN FAMILY: the file fontconfig picks for PATTERN as the user
# sees it, if it really is FAMILY (fc-match falls back to anything).
FC_CACHE="$(mktemp -d)"
trap 'rm -rf -- "$FC_CACHE"' EXIT
font_file() {
    command -v fc-match >/dev/null 2>&1 || return 0
    local out fam file
    if [[ -n $USER_HOME ]]; then
        out="$(env HOME="$USER_HOME" XDG_DATA_HOME="$USER_HOME/.local/share" XDG_CONFIG_HOME="$USER_HOME/.config" \
            XDG_CACHE_HOME="$FC_CACHE" fc-match -f '%{family}|%{file}\n' "$1" 2>/dev/null | head -1)"
    else
        out="$(XDG_CACHE_HOME="$FC_CACHE" fc-match -f '%{family}|%{file}\n' "$1" 2>/dev/null | head -1)"
    fi
    fam="${out%%|*}"
    file="${out#*|}"
    [[ ",$fam," == *",$2,"* && -f $file ]] && printf '%s' "$file"
    return 0
}

# name|fontconfig pattern|family
FONTS=(
    "display|Doto:weight=bold|Doto"
    "mono|Space Mono:style=Regular|Space Mono"
    "mono-bold|Space Mono:style=Bold|Space Mono"
    "icons|Symbols Nerd Font Mono|Symbols Nerd Font Mono"
)
PICTURE=""
[[ -n $USER_HOME && -f "$USER_HOME/Pictures/nothing-dots.png" ]] && PICTURE="$USER_HOME/Pictures/nothing-dots.png"

# ── Revert ───────────────────────────────────────────────────────────────
if [[ $MODE == revert ]]; then
    last="$(find "$BACKUPS" -mindepth 1 -maxdepth 1 -type d -name 'sddm-2*' 2>/dev/null | sort | tail -1)"
    [[ -n "$last" && -f "$last/current" ]] || { say "No SDDM theme backup found in $BACKUPS."; exit 1; }
    say "Restoring $last"
    rm -rf -- "$DST"
    if [[ -d "$last/theme" ]]; then
        mkdir -p -- "$THEMES"
        cp -a -- "$last/theme" "$DST"
        say "restored ${DST#"$ROOT"}"
    else
        say "removed  ${DST#"$ROOT"}"
    fi
    value="$(cat -- "$last/current")"
    set_current "$value"
    if [[ $value == "$UNSET" ]]; then
        say "restored ${CONF#"$ROOT"} [Theme] Current (unset: SDDM's default theme)"
    else
        say "restored ${CONF#"$ROOT"} [Theme] Current=$value"
    fi
    mv -- "$last" "$BACKUPS/reverted-$(basename "$last")"
    left="$(find "$BACKUPS" -mindepth 1 -maxdepth 1 -type d -name 'sddm-2*' | wc -l)"
    ((left)) && say "$left earlier run(s) left; run --revert again to step further back."
    say "Done."
    exit 0
fi

# ── Preflight ────────────────────────────────────────────────────────────
python3 "$REPO/plasma/tools/gen-plasmoids.py" --check >/dev/null || {
    say "error: generated files are stale. Run: python3 plasma/tools/gen-plasmoids.py"
    exit 1
}
[[ $MODE == check ]] || command -v kwriteconfig6 >/dev/null 2>&1 || {
    say "error: kwriteconfig6 not found (kde-frameworks/kconfig)."
    exit 1
}
[[ -d $THEMES || -n $ROOT ]] || say "warning: $THEMES doesn't exist; is SDDM installed (x11-misc/sddm)?"

current="$(read_current)"
found=()
for entry in "${FONTS[@]}"; do
    IFS='|' read -r name pattern family <<<"$entry"
    file="$(font_file "$pattern" "$family")"
    [[ -n $file ]] && found+=("$name|$file")
done

# ── Check ────────────────────────────────────────────────────────────────
if [[ $MODE == check ]]; then
    say "Would back up to ${BACKUPS#"$ROOT"}/sddm-$STAMP:"
    say "  [Theme] Current from ${CONF#"$ROOT"}"
    [[ -d $DST ]] && say "  the installed ${DST#"$ROOT"}"
    say "Would install the theme in ${DST#"$ROOT"}"
    for f in "${found[@]}"; do say "  font ${f%%|*}: ${f#*|}"; done
    ((${#found[@]} == ${#FONTS[@]})) || say "  (fonts not found are left to the system's fontconfig)"
    if [[ -n $PICTURE ]]; then
        say "  background: $PICTURE"
    else
        say "  background: plain charcoal (no ~/Pictures/nothing-dots.png${TARGET_USER:+ for $TARGET_USER})"
    fi
    say ""
    shown="$current"
    [[ $current == "$UNSET" || -z $current ]] && shown="SDDM's default"
    say "login theme  $shown -> $THEME_ID"
    over="$(overrides)"
    [[ -n $over ]] && say "warning: these files set another theme and win over ${CONF#"$ROOT"}:" && say "$over"
    exit 0
fi

[[ -z $USER_HOME ]] && say "warning: not run through sudo or doas: only system fonts, no background picture."

# ── Apply ────────────────────────────────────────────────────────────────
# A second run within the same second would reuse (and overwrite) the backup.
while [[ -e "$BACKUPS/sddm-$STAMP" || -e "$BACKUPS/reverted-sddm-$STAMP" ]]; do
    sleep 1
    STAMP="$(date +%Y%m%d-%H%M%S)"
done
backup="$BACKUPS/sddm-$STAMP"
mkdir -p -- "$backup"
chmod 700 -- "$BACKUPS" "$backup" 2>/dev/null || true
[[ -d $DST ]] && cp -a -- "$DST" "$backup/theme"
printf '%s' "$current" > "$backup/current"
say "backup   ${backup#"$ROOT"}"

rm -rf -- "$DST"
while IFS= read -r f; do
    install -Dm644 -- "$SRC/$f" "$DST/$f"
done < <(cd "$SRC" && find . -type f | sed 's#^\./##' | sort)

names=()
for f in "${found[@]}"; do
    name="${f%%|*}"
    file="${f#*|}"
    install -Dm644 -- "$file" "$DST/fonts/$name.ttf"
    # Doto is a variable font and Qt only lists its default (Black) instance
    # when an app loads it: cut the Bold one when fontTools is around
    # (Main.qml also asks for weight 700 on the axis).
    if [[ $name == display ]] && python3 -c 'import fontTools.varLib.instancer' 2>/dev/null; then
        python3 -m fontTools.varLib.instancer -q -o "$DST/fonts/$name.ttf" "$file" wght=700 ROND=0 2>/dev/null \
            || install -Dm644 -- "$file" "$DST/fonts/$name.ttf"
        chmod 644 -- "$DST/fonts/$name.ttf"
    fi
    names+=("$name")
done
say "fonts    ${names[*]:-none (system fonts)}"

{
    echo "[General]"
    if [[ -n $PICTURE ]]; then
        install -Dm644 -- "$PICTURE" "$DST/background.png"
        echo "background=background.png"
    fi
    echo "fonts=${names[*]}"
} > "$DST/theme.conf.user"
chmod 644 -- "$DST/theme.conf.user"
say "picture  ${PICTURE:-none (plain charcoal)}"
say "theme    ${DST#"$ROOT"}"

set_current "$THEME_ID"
say "selected in ${CONF#"$ROOT"}"
over="$(overrides)"
if [[ -n $over ]]; then
    say "warning: these files set another theme and win over ${CONF#"$ROOT"}; change them to $THEME_ID:"
    say "$over"
fi

say ""
say "Try it from your session (Esc doesn't quit; close the window):"
say "  sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/$THEME_ID"
say "SDDM itself stays off; turning it on is up to you (display-manager on OpenRC)."
say "Done. Undo: sudo plasma/sddm.sh --revert"
