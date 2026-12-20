#!/usr/bin/env bash
# Tests bin/mono-slate-idle with hyprctl, pidof and systemctl replaced by
# stubs that log what they're asked, and checks dotfiles/hypr/hypridle.conf:
# only keys hypridle reads, timeouts in order, every ~/.local/bin helper it
# runs is in bin/ and takes the arguments given.
set -uo pipefail
# The scripts keep this PATH (stubs first) instead of putting /usr/bin first.
export MONO_SLATE_KEEP_PATH=1
cd "$(dirname "$0")/.." || exit 1
LAPTOP="$PWD"
BIN="$LAPTOP/bin/mono-slate-idle"
CONF="$LAPTOP/dotfiles/hypr/hypridle.conf"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fail=0

check() {
    if [[ "$2" == "$3" ]]; then echo "  ok    $1"; else echo "  FAIL  $1: expected '$2', got '$3'"; fail=1; fi
}

mkdir -p "$T/stub"
export LOG="$T/log"
# hyprctl: `-j status` answers with $PROVIDER as the config provider.
cat >"$T/stub/hyprctl" <<'STUB'
#!/usr/bin/env bash
if [[ "$*" == "-j status" ]]; then
    printf '{\n    "configProvider": "%s",\n    "backend": "drm"\n}\n' "${PROVIDER:-lua}"
    exit 0
fi
echo "hyprctl $*" >>"$LOG"
echo ok
STUB
cat >"$T/stub/pidof" <<'STUB'
#!/usr/bin/env bash
[[ "$1" == hyprlock && -n "${LOCKED:-}" ]] && { echo 4242; exit 0; }
exit 1
STUB
cat >"$T/stub/systemctl" <<'STUB'
#!/usr/bin/env bash
echo "systemctl $*" >>"$LOG"
STUB
chmod +x "$T/stub/"*
export PATH="$T/stub:$PATH"

run() { : >"$LOG"; "$BIN" "$@" >/dev/null 2>&1; echo "$?"; }
log() { cat "$LOG"; }

# A power supply tree: battery (system), a mouse's battery, the charger.
supply() {  # name type [key=value ...]
    local d="$T/ps/$1"; mkdir -p "$d"; echo "$2" >"$d/type"; shift 2
    local kv; for kv in "$@"; do echo "${kv#*=}" >"$d/${kv%%=*}"; done
}
export MONO_SLATE_POWER_SUPPLY="$T/ps"

echo "mono-slate-idle"
run screen off >/dev/null
check "screen off, Lua config" 'hyprctl dispatch hl.dsp.dpms({ action = "off" })' "$(log)"
run screen on >/dev/null
check "screen on, Lua config" 'hyprctl dispatch hl.dsp.dpms({ action = "on" })' "$(log)"
PROVIDER=hyprlang run screen off >/dev/null
check "screen off, classic config" "hyprctl dispatch dpms off" "$(log)"
check "screen needs off or on" "1" "$(run screen dim)"

run locked-off >/dev/null
check "unlocked: screens stay on" "" "$(log)"
LOCKED=1 run locked-off >/dev/null
check "locked: screens off" 'hyprctl dispatch hl.dsp.dpms({ action = "off" })' "$(log)"
check "locked-off exits 0 either way" "0" "$(run locked-off)"

supply BAT0 Battery status=Discharging scope=System
supply hidpp_battery_0 Battery status=Discharging scope=Device
supply ACAD Mains online=0
run suspend >/dev/null
check "on battery: suspends" "systemctl suspend" "$(log)"
echo Charging >"$T/ps/BAT0/status"; echo 1 >"$T/ps/ACAD/online"
run suspend >/dev/null
check "charging: stays awake (a discharging mouse doesn't count)" "" "$(log)"
echo "Not charging" >"$T/ps/BAT0/status"
run suspend >/dev/null
check "plugged in, not charging: stays awake" "" "$(log)"
echo Full >"$T/ps/BAT0/status"
run suspend >/dev/null
check "full: stays awake" "" "$(log)"
rm -rf "$T/ps"; mkdir -p "$T/ps"
run suspend >/dev/null
check "no battery (desktop): stays awake" "" "$(log)"
check "no arguments: usage" "2" "$(run)"

echo "hypridle.conf"
# Keys hypridle reads (src/config/ConfigManager.cpp), as of 2026-12.
general_keys="lock_cmd unlock_cmd on_lock_cmd on_unlock_cmd before_sleep_cmd after_sleep_cmd ignore_dbus_inhibit ignore_systemd_inhibit ignore_wayland_inhibit inhibit_sleep"
listener_keys="timeout on-timeout on-resume ignore_inhibit"
bad=""
section=""
while IFS= read -r line; do
    line="${line%%#*}"
    [[ "$line" =~ ^[[:space:]]*$ ]] && continue
    if [[ "$line" =~ ^[[:space:]]*([a-z_]+)[[:space:]]*\{[[:space:]]*$ ]]; then section="${BASH_REMATCH[1]}"; continue; fi
    [[ "$line" =~ ^[[:space:]]*\}[[:space:]]*$ ]] && { section=""; continue; }
    key="$(sed -E 's/^[[:space:]]*([^=[:space:]]+)[[:space:]]*=.*/\1/' <<<"$line")"
    case "$section" in
        general) [[ " $general_keys " == *" $key "* ]] || bad+=" general:$key" ;;
        listener) [[ " $listener_keys " == *" $key "* ]] || bad+=" listener:$key" ;;
        *) bad+=" ${section:-top}:$key" ;;
    esac
done <"$CONF"
check "only keys hypridle reads" "" "$bad"
# condition_cmd is newer than Fedora's hypridle may be; $ is a hyprlang variable.
check "no condition_cmd, no \$" "0" "$(grep -cE 'condition_cmd|\$' "$CONF")"

mapfile -t timeouts < <(sed -nE 's/^[[:space:]]*timeout[[:space:]]*=[[:space:]]*([0-9]+).*/\1/p' "$CONF")
check "timeouts" "60 150 300 30 900" "${timeouts[*]}"

# Every helper call: the script exists and accepts the arguments.
calls="$(grep -oE '~/\.local/bin/[a-z-]+( [a-z0-9-]+)*' "$CONF" | sort -u)"
missing=""
while IFS= read -r c; do
    name="$(cut -d' ' -f1 <<<"$c")"; name="${name##*/}"
    [[ -x "$LAPTOP/bin/$name" ]] || missing+=" $name"
done <<<"$calls"
check "helpers are in bin/" "" "$missing"
# mono-slate-idle's calls all run (brightness's are in test-brightness.sh).
rejected=""
while IFS= read -r c; do
    [[ "$c" == *mono-slate-idle* ]] || continue
    read -ra args <<<"${c#*mono-slate-idle}"
    LOCKED=1 "$BIN" "${args[@]}" >/dev/null 2>&1 || rejected+=" '${args[*]}'"
done <<<"$calls"
check "mono-slate-idle accepts every call" "" "$rejected"

exit $fail
