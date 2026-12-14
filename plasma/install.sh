#!/usr/bin/env bash
# MONO SLATE for Plasma: installer.
#
# Themes the existing Plasma desktop; it doesn't change layouts or behaviour.
# Applies the parts built so far:
#
#   colors   MonoSlate colour scheme (generated from Theme.qml)
#   fonts    Noto Sans UI, Space Mono fixed-width
#   konsole  MONO SLATE colours + profile, set as default
#   kvantum  MonoSlate Kvantum style: every menu, dialog and widget in Qt apps
#   klassy   window frames: Klassy decoration with the "MONO SLATE" preset
#   plasma   MonoSlate Plasma Style: panels, popups, tooltips, task manager
#
# Every file it touches is copied to
# ~/.local/state/mono-slate/plasma-backups/<timestamp>/ first.
#
#   plasma/install.sh            apply
#   plasma/install.sh --check    show what would change, change nothing
#   plasma/install.sh --revert   undo the most recent run (repeat to go further back)
#
# Note: ~/.config/kdeglobals is also read by Qt apps in the Hyprland session
# (hyprqt6engine), so those pick up the same colours. That's intended.
# The Kvantum style only applies where the widget style is "kvantum": Plasma's
# kdeglobals here, and whatever your Hyprland Qt settings choose there.
# klassy-settings also regenerates its own "klassy" icon themes in
# ~/.local/share/icons; they're only used if you pick them.
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PLASMA="$REPO/plasma"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
KVANTUM_HOME="$CONFIG_HOME/Kvantum"
BACKUPS="${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate/plasma-backups"
STAMP="$(date +%Y%m%d-%H%M%S)"

MODE=apply
case "${1:-}" in
    --check) MODE=check ;;
    --revert) MODE=revert ;;
    "") ;;
    *) echo "usage: plasma/install.sh [--check|--revert]"; exit 2 ;;
esac

say() { printf '%s\n' "$*"; }

# Files this script may create or change.
TOUCHED=(
    "$CONFIG_HOME/kdeglobals"
    "$CONFIG_HOME/konsolerc"
    "$DATA_HOME/color-schemes/MonoSlate.colors"
    "$DATA_HOME/konsole/MonoSlate.colorscheme"
    "$DATA_HOME/konsole/MonoSlate.profile"
    "$KVANTUM_HOME/kvantum.kvconfig"
    "$KVANTUM_HOME/MonoSlate/MonoSlate.kvconfig"
    "$KVANTUM_HOME/MonoSlate/MonoSlate.svg"
    "$CONFIG_HOME/kwinrc"
    "$CONFIG_HOME/klassy/klassyrc"
    "$CONFIG_HOME/klassy/windecopresetsrc"
    "$CONFIG_HOME/plasmarc"
)

# Plasma Style: every generated file, installed under the same relative path.
STYLE_SRC="$PLASMA/desktoptheme/MonoSlate"
STYLE_DST="$DATA_HOME/plasma/desktoptheme/MonoSlate"
mapfile -t STYLE_FILES < <(cd "$STYLE_SRC" && find . -type f | sed 's#^\./##' | sort)
for f in "${STYLE_FILES[@]}"; do TOUCHED+=("$STYLE_DST/$f"); done

KLASSY_PRESET="MONO SLATE"
DECO_GROUP=org.kde.kdecoration2

# Tell KWin to reread kwinrc (decoration plugin, border size).
kwin_reload() { dbus-send --session --type=signal /KWin org.kde.KWin.reloadConfig >/dev/null 2>&1 || true; }

# Qt 6 font strings: family,size,-1,5,weight,0,…,1
font() { printf '%s,%s,-1,5,%s,0,0,0,0,0,0,0,0,0,0,1' "$1" "$2" "${3:-400}"; }
FONTS=(
    "General|font|$(font 'Noto Sans' 10)"
    "General|menuFont|$(font 'Noto Sans' 10)"
    "General|toolBarFont|$(font 'Noto Sans' 10)"
    "General|smallestReadableFont|$(font 'Noto Sans' 8)"
    "General|fixed|$(font 'Space Mono' 10)"
    "WM|activeFont|$(font 'Noto Sans' 10 500)"
)

# ── Revert ───────────────────────────────────────────────────────────────
if [[ $MODE == revert ]]; then
    last="$(find "$BACKUPS" -mindepth 1 -maxdepth 1 -type d -name '2*' 2>/dev/null | sort | tail -1)"
    [[ -n "$last" && -f "$last/manifest" ]] || { say "No backup found in $BACKUPS."; exit 1; }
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
    kwin_reload
    # Keep it, but out of the way, so the next --revert steps further back.
    mv -- "$last" "$BACKUPS/reverted-$(basename "$last")"
    say "Done. Log out and back in so every app rereads its settings."
    exit 0
fi

# ── Preflight ────────────────────────────────────────────────────────────
for gen in gen-colors.py gen-kvantum.py gen-klassy.py gen-plasmastyle.py; do
    python3 "$PLASMA/tools/$gen" --check >/dev/null || {
        say "error: generated files are stale. Run: python3 plasma/tools/$gen"
        exit 1
    }
done

missing=()
for cmd in kwriteconfig6 kreadconfig6 plasma-apply-colorscheme; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
if ((${#missing[@]})); then
    say "error: missing ${missing[*]} (installed with kde-plasma/plasma-meta)."
    exit 1
fi

have_kvantum=1
command -v kvantummanager >/dev/null 2>&1 || {
    have_kvantum=0
    say "warning: Kvantum not installed (x11-themes/kvantum); skipping the widget style."
}

have_klassy=1
command -v klassy-settings >/dev/null 2>&1 || {
    have_klassy=0
    say "warning: Klassy not installed (gui-apps/klassy); skipping window frames."
}
# klassy-settings is a Qt app even for its command-line options; without a
# display (run from a TTY) it can still work offscreen.
klassy() {
    if [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]]; then
        klassy-settings "$@"
    else
        QT_QPA_PLATFORM=offscreen klassy-settings "$@"
    fi
}

families="$(fc-list : family 2>/dev/null || true)"
for f in "Noto Sans" "Space Mono"; do
    grep -qiF -- "$f" <<<"$families" || say "warning: font '$f' not found; Plasma will substitute."
done

current="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme 2>/dev/null || true)"

# ── Check ────────────────────────────────────────────────────────────────
if [[ $MODE == check ]]; then
    say "Would back up to $BACKUPS/$STAMP:"
    for p in "${TOUCHED[@]}"; do
        if [[ -e "$p" ]]; then say "  $p"; else say "  $p (new)"; fi
    done
    say ""
    say "colour scheme  ${current:-none} -> MonoSlate"
    for entry in "${FONTS[@]}"; do
        IFS='|' read -r group key value <<<"$entry"
        now="$(kreadconfig6 --file kdeglobals --group "$group" --key "$key" 2>/dev/null || true)"
        say "font $group/$key  ${now:-default} -> ${value%%,-1*}"
    done
    say "accent colour  follows the scheme (custom/wallpaper accent cleared)"
    now="$(kreadconfig6 --file konsolerc --group 'Desktop Entry' --key DefaultProfile 2>/dev/null || true)"
    say "Konsole profile  ${now:-default} -> MonoSlate.profile"
    if ((have_kvantum)); then
        now="$(kreadconfig6 --file kdeglobals --group KDE --key widgetStyle 2>/dev/null || true)"
        say "widget style  ${now:-Breeze} -> kvantum (theme MonoSlate)"
    fi
    if ((have_klassy)); then
        now="$(kreadconfig6 --file kwinrc --group "$DECO_GROUP" --key library 2>/dev/null || true)"
        say "window frames  ${now:-org.kde.breeze} -> org.kde.klassy (preset $KLASSY_PRESET)"
        now="$(kreadconfig6 --file kwinrc --group "$DECO_GROUP" --key BorderSize 2>/dev/null || true)"
        say "border size  ${now:-Normal} -> None (2 px outline, resize area kept)"
    fi
    now="$(kreadconfig6 --file plasmarc --group Theme --key name 2>/dev/null || true)"
    say "Plasma Style  ${now:-default} -> MonoSlate"
    exit 0
fi

# ── Apply ────────────────────────────────────────────────────────────────
backup="$BACKUPS/$STAMP"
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
say "backup   $backup"

install -Dm644 "$PLASMA/color-schemes/MonoSlate.colors" "$DATA_HOME/color-schemes/MonoSlate.colors"
install -Dm644 "$PLASMA/konsole/MonoSlate.colorscheme" "$DATA_HOME/konsole/MonoSlate.colorscheme"
install -Dm644 "$PLASMA/konsole/MonoSlate.profile" "$DATA_HOME/konsole/MonoSlate.profile"

# Accent comes from the scheme: a custom or wallpaper accent would turn the
# inverted (light) selection red everywhere.
kwriteconfig6 --file kdeglobals --group General --key AccentColor --delete
kwriteconfig6 --file kdeglobals --group General --key accentColorFromWallpaper false
# plasma-apply-colorscheme skips the scheme that's already active, so force a
# re-apply after regenerating by switching through BreezeDark.
[[ $current == MonoSlate ]] && plasma-apply-colorscheme BreezeDark >/dev/null 2>&1 || true
plasma-apply-colorscheme MonoSlate
say "colours  MonoSlate"

for entry in "${FONTS[@]}"; do
    IFS='|' read -r group key value <<<"$entry"
    kwriteconfig6 --file kdeglobals --group "$group" --key "$key" "$value"
done
say "fonts    Noto Sans 10 / Space Mono 10"

kwriteconfig6 --file konsolerc --group 'Desktop Entry' --key DefaultProfile MonoSlate.profile
say "konsole  MONO SLATE profile"

if ((have_kvantum)); then
    install -Dm644 "$PLASMA/kvantum/MonoSlate/MonoSlate.kvconfig" "$KVANTUM_HOME/MonoSlate/MonoSlate.kvconfig"
    install -Dm644 "$PLASMA/kvantum/MonoSlate/MonoSlate.svg" "$KVANTUM_HOME/MonoSlate/MonoSlate.svg"
    kwriteconfig6 --file "$KVANTUM_HOME/kvantum.kvconfig" --group General --key theme MonoSlate
    kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle kvantum
    say "style    Kvantum MonoSlate"
fi

if ((have_klassy)); then
    # Presets carry the Klassy version; a different one needs --force (the
    # keys are still validated on import).
    preset="$PLASMA/klassy/MonoSlate.klpw"
    want="$(sed -n 's/^version=//p' "$preset")"
    have="$(klassy --version 2>/dev/null | awk '{print $NF}')"
    force=()
    if [[ "$have" != "$want" ]]; then
        say "warning: Klassy ${have:-?} installed, preset made for $want; importing with --force."
        force=(-f)
    fi
    # Load first, switch the plugin after: if the preset fails, KWin keeps
    # the current decoration.
    klassy "${force[@]}" -i "$preset" >/dev/null
    klassy -w "$KLASSY_PRESET" >/dev/null
    kwriteconfig6 --file kwinrc --group "$DECO_GROUP" --key library org.kde.klassy
    kwriteconfig6 --file kwinrc --group "$DECO_GROUP" --key theme Klassy
    kwin_reload
    say "frames   Klassy, preset $KLASSY_PRESET"
fi

for f in "${STYLE_FILES[@]}"; do
    install -Dm644 "$STYLE_SRC/$f" "$STYLE_DST/$f"
done
style_now="$(kreadconfig6 --file plasmarc --group Theme --key name 2>/dev/null || true)"
if command -v plasma-apply-desktoptheme >/dev/null 2>&1; then
    # Like the colour scheme: re-selecting the active style is a no-op, so go
    # through the default one to make Plasma reload regenerated SVGs.
    if [[ $style_now == MonoSlate ]]; then
        plasma-apply-desktoptheme default >/dev/null 2>&1 || true
    fi
    plasma-apply-desktoptheme MonoSlate >/dev/null
else
    kwriteconfig6 --file plasmarc --group Theme --key name --notify MonoSlate
fi
say "plasma   Plasma Style MonoSlate"

say ""
say "Done. Open apps pick up colours now; fonts and the widget style apply to"
say "newly started apps (log out and in to restart Plasma itself)."
say "Undo: plasma/install.sh --revert"
