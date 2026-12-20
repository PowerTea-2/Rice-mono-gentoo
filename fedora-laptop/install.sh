#!/usr/bin/env bash
# MONO SLATE OLED (Fedora laptop) — installer.
#
#   ./install.sh            install
#   ./install.sh --check    report packages and what would change; change nothing
#   ./install.sh --revert   undo the last install (the same as ./uninstall.sh)
#
# Packages: checked with rpm, never installed. The dnf lines to run are
# printed instead (Quickshell comes from a COPR).
#
# Places, with whatever is there first moved into
# ~/.local/state/mono-slate-oled/backups/<time>/ (listed in its manifest):
#   ~/.config/quickshell/mono-slate      link to quickshell/mono-slate
#   ~/.local/bin/mono-slate-*            links to bin/
#   ~/.config/hypr/mono_slate            link to dotfiles/hypr/mono_slate
#   ~/.config/hypr/hypridle.conf         link
#   ~/.config/hypr/hyprland.lua          copy (Hyprland reads user.lua and
#                                        user_settings.lua next to it)
#   ~/.config/hypr/hyprlock.conf         copy, with your home and this
#                                        checkout's path filled in
#   ~/.config/ghostty/themes/mono-slate-oled, ~/.config/starship.toml   links
#   ~/.icons/MonoSlate                   link to ../dotfiles/icons/MonoSlate
#                                        (cursors, shared with the desktop)
#   ~/.config/ghostty/config(.ghostty)   `theme = mono-slate-oled` added, the
#                                        colour keys it would override
#                                        commented out (a new file if none)
# Links follow `git pull`; after one that changes hyprland.lua or
# hyprlock.conf, run this again (--check says when).
set -Eeuo pipefail
# Fedora's own tools first: a sed, grep, find or sleep earlier on PATH (sbase,
# busybox, ...) can lack the options used here. Tests set MONO_SLATE_KEEP_PATH.
[[ -n "${MONO_SLATE_KEEP_PATH:-}" ]] || PATH="/usr/bin:/bin:$PATH"

LAPTOP="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(dirname -- "$LAPTOP")"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate-oled"
BACKUP="$STATE/backups/$(date +%Y%m%d-%H%M%S)-$$"

case "${1:-}" in
    "") CHECK=0 ;;
    --check) CHECK=1 ;;
    --revert) exec "$LAPTOP/uninstall.sh" ;;
    *) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

say() { printf '%s\n' "$*"; }

# ── What goes where ──────────────────────────────────────────────────────
# kind|source|destination   (kind: link, copy, render)
PLACES=(
    "link|$LAPTOP/quickshell/mono-slate|$CFG/quickshell/mono-slate"
    "link|$LAPTOP/dotfiles/hypr/mono_slate|$CFG/hypr/mono_slate"
    "link|$LAPTOP/dotfiles/hypr/hypridle.conf|$CFG/hypr/hypridle.conf"
    "copy|$LAPTOP/dotfiles/hypr/hyprland.lua|$CFG/hypr/hyprland.lua"
    "render|$LAPTOP/dotfiles/hypr/hyprlock.conf|$CFG/hypr/hyprlock.conf"
    "link|$LAPTOP/dotfiles/ghostty/themes/mono-slate-oled|$CFG/ghostty/themes/mono-slate-oled"
    "link|$LAPTOP/dotfiles/starship/starship.toml|$CFG/starship.toml"
    # The cursor theme is the desktop's (one copy for both machines). ~/.icons
    # is the folder every cursor loader searches.
    "link|$REPO/dotfiles/icons/MonoSlate|$HOME/.icons/MonoSlate"
)
for f in "$LAPTOP"/bin/mono-slate-*; do
    PLACES+=("link|$f|$HOME/.local/bin/${f##*/}")
done
# Ghostty reads config, then config.ghostty (1.3 and later): the theme line
# goes in the last one there is, or a new config.
G="$CFG/ghostty"
here() { [[ -e "$1" || -L "$1" ]]; }
if here "$G/config.ghostty"; then
    here "$G/config" && PLACES+=("ghostty|$G/config|$G/config")
    PLACES+=("ghostty-theme|$G/config.ghostty|$G/config.ghostty")
elif here "$G/config"; then
    PLACES+=("ghostty-theme|$G/config|$G/config")
else
    PLACES+=("ghostty-theme|-|$G/config")
fi

# Ghostty: keys in your config that would override the theme (colours,
# translucency, another theme) are commented out; the theme line goes last.
GHOSTTY_KEYS='background|foreground|cursor-color|cursor-text|selection-background|selection-foreground|palette|background-opacity|background-blur|theme'
GHOSTTY_THEME='theme = mono-slate-oled'

ghostty_conf() {  # your config (- for none), and "theme" if it gets the theme line
    if [[ "$1" != - ]]; then
        # Options before the operands: some seds read a -- after the script
        # as a file name.
        sed -E -e "/^[[:space:]]*${GHOSTTY_THEME}[[:space:]]*\$/!s/^([[:space:]]*($GHOSTTY_KEYS)[[:space:]]*=)/# (mono-slate-oled) \1/" -- "$1" || return
    fi
    if [[ "${2:-}" == theme ]] && ! { [[ "$1" != - ]] && grep -qxE -e "[[:space:]]*${GHOSTTY_THEME}[[:space:]]*" -- "$1"; }; then
        [[ "$1" != - && -s "$1" ]] && printf '\n'
        printf '%s\n' "# MONO SLATE OLED: colours, see-through background, font and padding" "$GHOSTTY_THEME"
    fi
}

# The file a copy, render or ghostty edit writes.
content() {  # kind source
    case "$1" in
        copy) cat -- "$2" ;;
        render) sed -e "s|@HOME@|$HOME|g" -e "s|@REPO@|$LAPTOP|g" -- "$2" ;;
        ghostty) ghostty_conf "$2" ;;
        ghostty-theme) ghostty_conf "$2" theme ;;
    esac
}

# ── Packages ─────────────────────────────────────────────────────────────
# package|command or file it provides, or font:<family> ("-": rpm only)|need|what for
PACKAGES=(
    "hyprland|Hyprland|required|the compositor (0.57 or newer: Lua config)"
    "hyprlock|hyprlock|required|lock screen"
    "hypridle|hypridle|required|dim, screen off, lock, suspend"
    "quickshell|qs|required|the shell (COPR errornointernet/quickshell)"
    "wl-clipboard|wl-copy|required|copy and paste"
    "cliphist|cliphist|required|clipboard history (Super + V)"
    "grim|grim|required|screenshots"
    "slurp|slurp|required|choosing a screenshot region"
    "playerctl|playerctl|required|media keys"
    "libnotify|notify-send|required|notifications from the scripts"
    "google-noto-sans-fonts|font:Noto Sans|required|interface font"
    "google-noto-sans-mono-fonts|font:Noto Sans Mono|required|monospace font"
    "ghostty|ghostty|recommended|terminal (COPR scottames/ghostty; another one: terminal in user_settings.lua)"
    "hyprpolkitagent|/usr/libexec/hyprpolkitagent|recommended|password prompts"
    "wf-recorder|wf-recorder|recommended|screen recording"
    "swappy|swappy|recommended|editing screenshots (satty works too)"
    "hyprsunset|hyprsunset|recommended|night light"
    "pavucontrol|pavucontrol|recommended|volume mixer"
    "cava|cava|optional|visualiser"
    "starship|starship|optional|prompt"
    "brightnessctl|brightnessctl|optional|backlight fallback (logind comes first)"
)

# Installed font families, one per line (fc-list joins a font's names with commas).
families="$(fc-list : family 2>/dev/null || true)"
families="${families//,/$'\n'}"

have_pkg() {  # package check
    if command -v rpm >/dev/null 2>&1 && rpm -q --quiet -- "$1" 2>/dev/null; then return 0; fi
    case "$2" in
        -) return 1 ;;
        # Any package with the family will do (Fedora ships variable fonts,
        # google-noto-sans-vf-fonts, under other names).
        font:*) grep -qixF -- "${2#font:}" <<<"$families" ;;
        /*) [[ -e "$2" ]] ;;
        *) command -v -- "$2" >/dev/null 2>&1 ;;
    esac
}

say "Packages"
declare -A missing=()
for p in "${PACKAGES[@]}"; do
    IFS='|' read -r pkg check need why <<<"$p"
    if have_pkg "$pkg" "$check"; then
        say "  ok       $pkg"
    else
        say "  missing  $pkg ($need): $why"
        missing[$need]+=" $pkg"
    fi
done

if command -v Hyprland >/dev/null 2>&1; then
    v="$(Hyprland --version 2>/dev/null | sed -nE 's/^Hyprland ([0-9]+)\.([0-9]+).*/\1 \2/p' | head -n 1)"
    if [[ -n "$v" ]] && read -r major minor <<<"$v" && (( major == 0 && minor < 57 )); then
        say "  old      Hyprland $major.$minor: the config needs 0.57 or newer (Lua)"
    fi
fi

fonts_missing=()
for font in "Doto" "Symbols Nerd Font Mono" "Space Mono"; do
    grep -qiF -- "$font" <<<"$families" || fonts_missing+=("$font")
done

if ((${#missing[@]})) || ((${#fonts_missing[@]})); then
    say ""
    say "To install (not run for you):"
    all="${missing[required]:-}${missing[recommended]:-}"
    [[ "$all" == *" quickshell"* ]] && say "  sudo dnf copr enable errornointernet/quickshell"
    [[ "$all" == *" ghostty"* ]] && say "  sudo dnf copr enable scottames/ghostty"
    [[ -n "${missing[required]:-}" ]] && say "  sudo dnf install${missing[required]}"
    [[ -n "${missing[recommended]:-}" ]] && say "  sudo dnf install${missing[recommended]}   # recommended"
    [[ -n "${missing[optional]:-}" ]] && say "  sudo dnf install${missing[optional]}   # optional"
    for font in "${fonts_missing[@]}"; do
        case "$font" in
            Doto) say "  Doto (clock font): download from fonts.google.com/specimen/Doto into ~/.local/share/fonts, then fc-cache" ;;
            "Space Mono") say "  Space Mono (terminal font): download from fonts.google.com/specimen/Space+Mono into ~/.local/share/fonts, then fc-cache" ;;
            *) say "  $font (icons): NerdFontsSymbolsOnly.zip from github.com/ryanoasis/nerd-fonts releases into ~/.local/share/fonts, then fc-cache" ;;
        esac
    done
    say "  Package names are Fedora's as known when this was written: tools/probe.sh shows what's installed."
fi

# ── Files ────────────────────────────────────────────────────────────────
say ""
say "Files"
for place in "${PLACES[@]}"; do
    IFS='|' read -r kind src dst <<<"$place"
    [[ "$kind" == ghostty* || -e "$src" ]] || { say "error: $src not found. Run install.sh from the complete checkout."; exit 1; }
done

moved=0
record() { ((CHECK)) || { mkdir -p -- "$BACKUP"; printf '%s\n' "$*" >>"$BACKUP/manifest"; }; }

for place in "${PLACES[@]}"; do
    IFS='|' read -r kind src dst <<<"$place"

    if [[ "$kind" == link ]]; then
        if [[ -L "$dst" && "$(readlink -f -- "$dst")" == "$(readlink -f -- "$src")" ]]; then
            say "  ok       $dst"
            continue
        fi
    elif [[ -f "$dst" && ! -L "$dst" ]] && cmp -s -- "$dst" <(content "$kind" "$src"); then
        say "  ok       $dst"
        continue
    fi

    # A written file is made before anything is moved (a Ghostty edit from
    # your file where it is), so if that fails, this one stays as it was.
    if [[ "$kind" != link ]] && ((!CHECK)); then
        mkdir -p -- "$(dirname -- "$dst")"
        new="$dst.mono-slate-new.$$"
        if ! content "$kind" "$src" >"$new"; then
            rm -f -- "$new"
            say "error: couldn't write $dst; it's unchanged. ./uninstall.sh undoes what this run placed."
            exit 1
        fi
    fi

    if [[ -e "$dst" || -L "$dst" ]]; then
        rel="${dst#"$HOME"/}"
        say "  backup   $dst -> $BACKUP/files/$rel"
        if ((!CHECK)); then
            mkdir -p -- "$(dirname -- "$BACKUP/files/$rel")"
            mv -- "$dst" "$BACKUP/files/$rel"
            record "moved|$dst|$BACKUP/files/$rel"
            # The undo compares a Ghostty edit against your file, now here.
            [[ "$kind" == ghostty* ]] && src="$BACKUP/files/$rel"
        fi
        moved=1
    fi

    case "$kind" in
        link) say "  link     $dst -> $src" ;;
        ghostty) say "  write    $dst (colour keys commented out)" ;;
        ghostty-theme) say "  write    $dst ($GHOSTTY_THEME added, colour keys commented out)" ;;
        *) say "  write    $dst ($kind of ${src#"$LAPTOP"/})" ;;
    esac
    ((CHECK)) && continue
    mkdir -p -- "$(dirname -- "$dst")"
    case "$kind" in
        link) ln -s -- "$src" "$dst" ;;
        *) mv -- "$new" "$dst" ;;
    esac
    record "placed|$kind|$src|$dst"
done

if ((CHECK)); then
    say "(check only, nothing changed)"
    exit 0
fi

[[ -f "$BACKUP/manifest" ]] && say "" && say "Undo: ./uninstall.sh (manifest: $BACKUP/manifest)"
((moved)) && say "What was there before is in $BACKUP/files/."

cat <<EOF

Next:
  1. Log out and pick Hyprland at the login screen.
  2. tools/probe.sh reports your panel, lid switch, touchpad and backlight.
     Values to change go in ~/.config/hypr/user_settings.lua, e.g.
       return { panel = { scale = "1.5" } }
  3. Open a new Ghostty window for its theme.
EOF
