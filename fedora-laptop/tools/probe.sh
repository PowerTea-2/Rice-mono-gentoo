#!/usr/bin/env bash
# MONO SLATE OLED (Fedora laptop) — what this laptop reports, to check the
# config against (and to paste back when something doesn't fit). Reads
# only; changes nothing. Leaves out names, serial numbers and addresses.
#
#   tools/probe.sh
#
# Ends with the ~/.config/hypr/user_settings.lua values it suggests.
set -uo pipefail
# Fedora's own tools first: a sed, grep, find or sleep earlier on PATH (sbase,
# busybox, ...) can lack the options used here. Tests set MONO_SLATE_KEEP_PATH.
[[ -n "${MONO_SLATE_KEEP_PATH:-}" ]] || PATH="/usr/bin:/bin:$PATH"
LAPTOP="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SYS="${MONO_SLATE_SYS:-/sys}"
DEVICES="${MONO_SLATE_INPUT_DEVICES:-/proc/bus/input/devices}"

section() { printf '\n── %s\n' "$1"; }
have() { command -v "$1" >/dev/null 2>&1; }
val() { cat "$1" 2>/dev/null || echo "?"; }

section "System"
echo "release   $(val /etc/fedora-release)"
echo "kernel    $(uname -r)"
echo "session   ${XDG_SESSION_TYPE:-?} / ${XDG_CURRENT_DESKTOP:-?}"
for c in Hyprland hyprlock hypridle qs ghostty; do
    if have "$c"; then
        printf '%-9s %s\n' "$c" "$("$c" --version 2>/dev/null | head -n 1)"
    else
        printf '%-9s not installed\n' "$c"
    fi
done

section "GPU"
for card in "$SYS"/class/drm/card[0-9]; do
    [[ -e "$card/device" ]] || continue
    drv="$(readlink "$card/device/driver" 2>/dev/null)"
    echo "${card##*/}     vendor $(val "$card/device/vendor") device $(val "$card/device/device") driver ${drv##*/}"
done

section "Panel"
panel=""
for con in "$SYS"/class/drm/card*-eDP-*; do
    [[ -e "$con" ]] || continue
    name="${con##*/}"; name="${name#card*-}"
    [[ -z "$panel" ]] && panel="$name"
    echo "$name   $(val "$con/status"), modes: $(head -n 3 "$con/modes" 2>/dev/null | paste -sd' ')"
done
[[ -z "$panel" ]] && echo "no eDP connector found"
if have hyprctl && hyprctl -j monitors all >/dev/null 2>&1; then
    hyprctl -j monitors all | python3 -c '
import json, sys
for m in json.load(sys.stdin):
    print(f"hyprland  {m[\"name\"]}: {m[\"width\"]}x{m[\"height\"]} @ {m[\"refreshRate\"]:.2f} Hz, scale {m[\"scale\"]}, "
          f"{\"on\" if not m.get(\"disabled\") else \"off\"}, vrr {m.get(\"vrr\")}")'
fi

section "Lid, power key, touchpad"
lid=""
while IFS= read -r line; do
    n="${line#*Name=\"}"; n="${n%\"}"
    case "$n" in
        *[Ll]id*) echo "lid       $n"; [[ -z "$lid" ]] && lid="$n" ;;
        *"Power Button"*) echo "power     $n" ;;
        *[Tt]ouchpad*) echo "touchpad  $n" ;;
    esac
done < <(grep '^N: Name=' "$DEVICES" 2>/dev/null)
[[ -z "$lid" ]] && echo "no lid switch found"
if have libinput && libinput list-devices >/dev/null 2>&1; then
    libinput list-devices 2>/dev/null | awk '/^Device:/{d=$0} /^Size:/{if (d ~ /[Tt]ouchpad/) print "size      " $2}'
fi

section "Backlight"
for b in "$SYS"/class/backlight/*; do
    [[ -e "$b" ]] || continue
    echo "${b##*/}   type $(val "$b/type"), $(val "$b/brightness") of $(val "$b/max_brightness")"
done
for k in "$SYS"/class/leds/*::kbd_backlight; do
    [[ -e "$k" ]] || continue
    echo "keyboard  ${k##*/}, $(val "$k/brightness") of $(val "$k/max_brightness")"
done
if have busctl; then
    if busctl introspect org.freedesktop.login1 /org/freedesktop/login1/session/auto 2>/dev/null | grep -q SetBrightness; then
        echo "logind    SetBrightness available (no root needed)"
    else
        echo "logind    SetBrightness not available: brightnessctl is the fallback"
    fi
fi

section "Power"
for s in "$SYS"/class/power_supply/*; do
    [[ -e "$s" ]] || continue
    t="$(val "$s/type")"
    case "$t" in
        Battery) echo "${s##*/}   battery, $(val "$s/status"), $(val "$s/capacity") %, scope $(val "$s/scope")" ;;
        *) echo "${s##*/}   $t, online $(val "$s/online")" ;;
    esac
done
if have powerprofilesctl; then
    echo "profile   $(powerprofilesctl get 2>/dev/null)"
elif have busctl && busctl --system list 2>/dev/null | grep -q net.hadess.PowerProfiles; then
    echo "profile   net.hadess.PowerProfiles on the bus"
else
    echo "profile   no power profile service"
fi

section "Video encoding (recording)"
if have vainfo; then
    vainfo 2>/dev/null | grep -E 'VAProfile(H264|HEVC|AV1).*VAEntrypointEncSlice' | sed 's/^[[:space:]]*/vaapi     /' \
        || echo "vaapi     no hardware encoders"
else
    echo "vaapi     vainfo not installed (libva-utils)"
fi
have ffmpeg && ffmpeg -hide_banner -encoders 2>/dev/null | awk '/(h264|hevc|av1)_vaapi|libx264|libopenh264/{print "ffmpeg    " $2}'

section "Packages"
"$LAPTOP/install.sh" --check 2>/dev/null | sed -n '2,/^$/p' | sed '/^$/d'

section "Suggested ~/.config/hypr/user_settings.lua"
echo "-- Only what differs from mono_slate/settings.lua is needed."
echo "return {"
[[ -n "$panel" && "$panel" != "eDP-1" ]] && echo "    panel = { output = \"$panel\" },"
[[ -n "$lid" && "$lid" != "Lid Switch" ]] && echo "    lid = \"$lid\","
echo "}"
