#!/usr/bin/env bash
# MONO SLATE for Plasma: the global theme org.monoslate.desktop.
#
#   splash  while Plasma starts: Dot wakes up over the MONO SLATE wordmark
#   logout  Shut Down…, Restart… and Log Out… open the session menu's design:
#           action tiles with L E U H R S keys; log out, restart and shut down
#           ask for a second press
#   lock    the lock screen shows ~/Pictures/nothing-dots.png, as hyprlock
#           does (only when that picture exists)
#   theme   "MONO SLATE" is the current theme in System Settings → Colors &
#           Themes → Global Theme
#
# Panels stay as they are (that's panel.sh). Applying MONO SLATE again from
# System Settings with "Desktop and window layout" ticked replaces your
# panels with its default layout, as any global theme does.
#
# Plasma 6.7 builds the lock screen from the desktop shell and the volume and
# brightness popups into plasmashell, so a global theme can't redraw them.
# They take the MONO SLATE colours and Plasma Style from plasma/install.sh.
#
# Before changing anything it saves the settings it changes to
# ~/.local/state/mono-slate/plasma-backups/theme-<timestamp>/. Undo puts back
# only those settings.
#
#   plasma/theme.sh            apply
#   plasma/theme.sh --check    show what would change, change nothing
#   plasma/theme.sh --revert   undo the last run (repeat to step further back)
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PLASMA="$REPO/plasma"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
BACKUPS="${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate/plasma-backups"
STAMP="$(date +%Y%m%d-%H%M%S)"

MODE=apply
case "${1:-}" in
    --check) MODE=check ;;
    --revert) MODE=revert ;;
    "") ;;
    *) echo "usage: plasma/theme.sh [--check|--revert]"; exit 2 ;;
esac

say() { printf '%s\n' "$*"; }

THEME_ID=org.monoslate.desktop
THEME_SRC="$PLASMA/look-and-feel/$THEME_ID"
THEME_DST="$DATA_HOME/plasma/look-and-feel/$THEME_ID"
PICTURE="$(xdg-user-dir PICTURES 2>/dev/null || true)"
[[ -n "$PICTURE" && "$PICTURE" != "$HOME" ]] || PICTURE="$HOME/Pictures"
PICTURE="$PICTURE/nothing-dots.png"

mapfile -t THEME_FILES < <(cd "$THEME_SRC" && find . -type f | sed 's#^\./##' | sort)
TOUCHED=()
for f in "${THEME_FILES[@]}"; do TOUCHED+=("$THEME_DST/$f"); done

# Settings it changes: file|groups|key|value, nested groups separated by "/".
SETTINGS=(
    "ksplashrc|KSplash|Engine|KSplashQML"
    "ksplashrc|KSplash|Theme|$THEME_ID"
    "kdeglobals|KDE|LookAndFeelPackage|$THEME_ID"
)
if [[ -f "$PICTURE" ]]; then
    SETTINGS+=(
        "kscreenlockerrc|Greeter|WallpaperPlugin|org.kde.image"
        "kscreenlockerrc|Greeter/Wallpaper/org.kde.image/General|Image|file://$PICTURE"
    )
fi
UNSET=$'\x01unset'

# group_args "A/B/C": --group A --group B --group C
group_args() {
    local g
    local -a parts
    IFS=/ read -ra parts <<<"$1"
    for g in "${parts[@]}"; do printf -- '--group\n%s\n' "$g"; done
}

# read_setting FILE GROUPS KEY: the value, or $UNSET.
read_setting() {
    local -a groups
    mapfile -t groups < <(group_args "$2")
    kreadconfig6 --file "$1" "${groups[@]}" --key "$3" --default "$UNSET" 2>/dev/null || printf '%s' "$UNSET"
}

# write_setting FILE GROUPS KEY VALUE (VALUE $UNSET deletes the key).
write_setting() {
    local -a groups
    mapfile -t groups < <(group_args "$2")
    if [[ $4 == "$UNSET" ]]; then
        kwriteconfig6 --file "$1" "${groups[@]}" --key "$3" --notify --delete
    else
        kwriteconfig6 --file "$1" "${groups[@]}" --key "$3" --notify "$4"
    fi
}

shown() { [[ $1 == "$UNSET" ]] && printf '%s' "${2:-unset}" || printf '%s' "$1"; }

# ── Revert ───────────────────────────────────────────────────────────────
if [[ $MODE == revert ]]; then
    last="$(find "$BACKUPS" -mindepth 1 -maxdepth 1 -type d -name 'theme-2*' 2>/dev/null | sort | tail -1)"
    [[ -n "$last" && -f "$last/manifest" ]] || { say "No global theme backup found in $BACKUPS."; exit 1; }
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
    [[ -d "$THEME_DST" ]] && find "$THEME_DST" -depth -type d -empty -delete
    if [[ -f "$last/settings" ]]; then
        while IFS='|' read -r file groups key value; do
            write_setting "$file" "$groups" "$key" "$value"
            say "restored $file [${groups//\//][}] $key=$(shown "$value")"
        done < "$last/settings"
    fi
    mv -- "$last" "$BACKUPS/reverted-$(basename "$last")"
    left="$(find "$BACKUPS" -mindepth 1 -maxdepth 1 -type d -name 'theme-2*' | wc -l)"
    ((left)) && say "$left earlier run(s) left; run --revert again to step further back."
    say "Done."
    exit 0
fi

# ── Preflight ────────────────────────────────────────────────────────────
python3 "$PLASMA/tools/gen-plasmoids.py" --check >/dev/null || {
    say "error: generated files are stale. Run: python3 plasma/tools/gen-plasmoids.py"
    exit 1
}
for cmd in kwriteconfig6 kreadconfig6; do
    command -v "$cmd" >/dev/null 2>&1 || { say "error: $cmd not found (kde-frameworks/kconfig)."; exit 1; }
done

engine_now="$(read_setting ksplashrc KSplash Engine)"
splash_now="$(read_setting ksplashrc KSplash Theme)"
theme_now="$(read_setting kdeglobals KDE LookAndFeelPackage)"
lock_now="$(read_setting kscreenlockerrc Greeter/Wallpaper/org.kde.image/General Image)"
plugin_now="$(read_setting kscreenlockerrc Greeter WallpaperPlugin)"
# Plasma's day/night global theme switching would apply Breeze over this.
auto_now="$(read_setting kdeglobals KDE AutomaticLookAndFeel)"
auto_note="warning: System Settings switches global themes by time of day (Global Theme → Light/Dark);
         it will replace MONO SLATE. Turn that off to keep it."

# ── Check ────────────────────────────────────────────────────────────────
if [[ $MODE == check ]]; then
    say "Would back up to $BACKUPS/theme-$STAMP:"
    say "  the settings it changes"
    say "Would install ${#THEME_FILES[@]} files in $THEME_DST"
    say ""
    if [[ ${engine_now,,} == none ]]; then
        say "splash screen  off -> MONO SLATE"
    else
        say "splash screen  $(shown "$splash_now" Breeze) -> MONO SLATE ($THEME_ID)"
    fi
    say "global theme   $(shown "$theme_now" org.kde.breeze.desktop) -> $THEME_ID (logout screen; panels untouched)"
    if [[ -f "$PICTURE" ]]; then
        [[ $(shown "$plugin_now" org.kde.image) == org.kde.image ]] || say "lock screen    wallpaper plugin $plugin_now -> org.kde.image"
        say "lock screen    $(shown "$lock_now" "Plasma's default picture") -> $PICTURE"
    else
        say "lock screen    left alone ($PICTURE not found)"
    fi
    [[ ${auto_now,,} == true ]] && say "" && say "$auto_note"
    exit 0
fi

# ── Apply ────────────────────────────────────────────────────────────────
# A second run within the same second would reuse (and overwrite) the backup.
while [[ -e "$BACKUPS/theme-$STAMP" || -e "$BACKUPS/reverted-theme-$STAMP" ]]; do
    sleep 1
    STAMP="$(date +%Y%m%d-%H%M%S)"
done
backup="$BACKUPS/theme-$STAMP"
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
    IFS='|' read -r file groups key _ <<<"$entry"
    printf '%s|%s|%s|%s\n' "$file" "$groups" "$key" "$(read_setting "$file" "$groups" "$key")" >> "$backup/settings"
done
say "backup   $backup"

# A file left from an older version would still be in the package.
if [[ -d "$THEME_DST" ]]; then
    while IFS= read -r old; do
        rel="${old#"$THEME_DST"/}"
        printf '%s\n' "${THEME_FILES[@]}" | grep -qxF -- "$rel" && continue
        install -Dm644 -- "$old" "$backup/files$old"
        echo "present|$old" >> "$backup/manifest"
        rm -f -- "$old"
    done < <(find "$THEME_DST" -type f)
fi
for f in "${THEME_FILES[@]}"; do
    install -Dm644 "$THEME_SRC/$f" "$THEME_DST/$f"
done
say "theme    $THEME_DST"

for entry in "${SETTINGS[@]}"; do
    IFS='|' read -r file groups key value <<<"$entry"
    write_setting "$file" "$groups" "$key" "$value"
done
say "splash   MONO SLATE (next login)"
say "logout   MONO SLATE (Shut Down…, Restart…, Log Out…)"
if [[ -f "$PICTURE" ]]; then
    say "lock     $PICTURE"
else
    say "lock     left alone ($PICTURE not found)"
fi

[[ ${auto_now,,} == true ]] && say "$auto_note"

say ""
say "Try them now:"
say "  ksplashqml --test --window $THEME_ID     (Esc closes)"
say "  ksmserver-logout-greeter --windowed      (the buttons are real; Esc cancels)"
say "Done. Undo: plasma/theme.sh --revert"
