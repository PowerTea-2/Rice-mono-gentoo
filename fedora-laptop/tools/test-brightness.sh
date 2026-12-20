#!/usr/bin/env bash
# Tests bin/mono-slate-brightness against a fake sysfs tree, with busctl,
# brightnessctl and qs replaced by stubs that log their calls.
set -uo pipefail
# The scripts keep this PATH (stubs first) instead of putting /usr/bin first.
export MONO_SLATE_KEEP_PATH=1
cd "$(dirname "$0")/.." || exit 1
BIN="$PWD/bin/mono-slate-brightness"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fail=0

check() {  # description expected actual
    if [[ "$2" == "$3" ]]; then echo "  ok    $1"; else echo "  FAIL  $1: expected '$2', got '$3'"; fail=1; fi
}

mkdev() {  # class name type max value
    local d="$T/sys/class/$1/$2"
    mkdir -p "$d"
    [[ -n "$3" ]] && echo "$3" >"$d/type"
    echo "$4" >"$d/max_brightness"
    echo "$5" >"$d/brightness"
}
val() { cat "$T/sys/class/$1/$2/brightness"; }

# Stubs: busctl writes the value into the fake tree; qs fails unless told.
mkdir -p "$T/stub" "$T/run"
cat >"$T/stub/busctl" <<'EOF'
#!/usr/bin/env bash
echo "busctl $*" >>"$FAKE/calls"
[[ -e "$FAKE/busctl-fails" ]] && exit 1
echo "${10}" >"$FAKE/sys/class/$8/$9/brightness"
EOF
cat >"$T/stub/brightnessctl" <<'EOF'
#!/usr/bin/env bash
echo "brightnessctl $*" >>"$FAKE/calls"
class=${2#--class=}; dev=${3#--device=}
echo "$5" >"$FAKE/sys/class/$class/$dev/brightness"
EOF
cat >"$T/stub/qs" <<'EOF'
#!/usr/bin/env bash
echo "qs $*" >>"$FAKE/calls"
[[ -e "$FAKE/shell-up" ]]
EOF
chmod +x "$T/stub/"*

run() { FAKE="$T" PATH="$T/stub:$PATH" MONO_SLATE_SYSFS="$T/sys" XDG_RUNTIME_DIR="$T/run" "$BIN" "$@"; }

echo "mono-slate-brightness"

# Kernel preference: firmware over raw.
mkdev backlight acpi_video0 firmware 100 50
mkdev backlight amdgpu_bl1 raw 255 92
run set 50 && check "firmware backlight preferred" "25" "$(val backlight acpi_video0)"
rm -rf "$T/sys/class/backlight/acpi_video0"

check "perceptual read: raw 92/255 is 60 %" "60" "$(run get)"
run up;   check "up: 65 % is raw 108" "108" "$(val backlight amdgpu_bl1)"
run down; check "down: back to 60 % (raw 92)" "92" "$(val backlight amdgpu_bl1)"
echo 100 >"$T/sys/class/backlight/amdgpu_bl1/brightness"   # 62.6 %
run up;   check "up from 63 % lands on 65 %" "108" "$(val backlight amdgpu_bl1)"
run set 0; check "never off" "1" "$(val backlight amdgpu_bl1)"
run set 100; check "full" "255" "$(val backlight amdgpu_bl1)"
grep -q 'SetBrightness ssu backlight amdgpu_bl1 255' "$T/calls"; check "logind SetBrightness" "0" "$?"

# hypridle: dim remembers, restore returns; dimming never brightens.
echo 92 >"$T/sys/class/backlight/amdgpu_bl1/brightness"
run dim 10; check "dim to 10 %" "3" "$(val backlight amdgpu_bl1)"
check "level remembered" "92" "$(cat "$T/run/mono-slate-brightness")"
run restore; check "restore" "92" "$(val backlight amdgpu_bl1)"
check "memory cleared" "no" "$([[ -e "$T/run/mono-slate-brightness" ]] && echo yes || echo no)"
echo 1 >"$T/sys/class/backlight/amdgpu_bl1/brightness"
run dim 10; check "dim never brightens" "1" "$(val backlight amdgpu_bl1)"
run restore; check "nothing to restore" "1" "$(val backlight amdgpu_bl1)"

# Fallback when logind refuses.
touch "$T/busctl-fails"
run set 60; check "brightnessctl fallback" "92" "$(val backlight amdgpu_bl1)"
rm -f "$T/busctl-fails"

# The running shell takes up/down/set (it shows the island).
: >"$T/calls"; touch "$T/shell-up"
run up
check "up through the shell" "qs -c mono-slate ipc call brightness up" "$(head -n1 "$T/calls")"
check "no direct write then" "1" "$(wc -l <"$T/calls" | tr -d ' ')"
rm -f "$T/shell-up"

# Keyboard backlight.
mkdev leds "asus::kbd_backlight" "" 3 1
run kbd up;    check "kbd up" "2" "$(val leds asus::kbd_backlight)"
run kbd off;   check "kbd off" "0" "$(val leds asus::kbd_backlight)"
run kbd restore; check "kbd restore" "2" "$(val leds asus::kbd_backlight)"
echo 3 >"$T/sys/class/leds/asus::kbd_backlight/brightness"
run kbd cycle; check "kbd cycle wraps" "0" "$(val leds asus::kbd_backlight)"
run kbd down;  check "kbd stays at off" "0" "$(val leds asus::kbd_backlight)"

# No backlight: a clear error.
rm -rf "$T/sys/class/backlight/amdgpu_bl1"
out="$(run get 2>&1)"; rc=$?
check "no backlight fails" "1" "$rc"
check "…with a message" "mono-slate-brightness: no backlight in /sys/class/backlight" "${out/$T/}"

exit $fail
