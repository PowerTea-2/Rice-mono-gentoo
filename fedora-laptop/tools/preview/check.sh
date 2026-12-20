#!/usr/bin/env bash
# Development check for the Fedora laptop edition: lint its shell QML, test its
# scripts and Hyprland config, and load every preview offscreen.
# Fails on QML syntax errors, any runtime QML warning or a failed test.
# Needs PySide6 ≥ 6.8; the Hyprland checks need lupa (skipped without it).
set -uo pipefail
cd "$(dirname "$0")" || exit 1
OUT="${TMPDIR:-/tmp}/mono-slate-laptop-check"
mkdir -p "$OUT"
fail=0

mapfile -t qmlfiles < <(find ../../quickshell -name '*.qml')

# Name clashes with framework types (see reserved-names.txt).
for f in "${qmlfiles[@]}"; do
    n="$(basename "$f" .qml)"
    if grep -qx -- "$n" reserved-names.txt; then
        echo "CLASH   $n ($f) shadows a Quickshell/Qt type"; fail=1
    fi
done

for f in "${qmlfiles[@]}"; do
    if pyside6-qmllint "$f" 2>&1 | grep -q '\[syntax\]'; then
        echo "SYNTAX  $f"; fail=1
    fi
done

run() {  # name file [QUERY] [GRAB_MS]
    local log
    log="$(QUERY="${3:-}" GRAB_MS="${4:-2500}" timeout 60 python3 render.py "$2" "$OUT/$1.png" 2>&1)"
    local rc=$?
    if [[ $rc -ne 0 ]]; then
        echo "FAIL    $1"; grep -v '^qml: \[mono-slate\]' <<<"$log" | sort -u | head -5; fail=1
    else
        echo "ok      $1"
    fi
}

if command -v node >/dev/null; then
    TZ=Europe/Zagreb node calendar-test.js || fail=1
    node overview-test.js || fail=1
else
    echo "skip    calendar and overview layout tests (node not installed)"
fi

# Laptop scripts against stubbed sysfs, systemd-inhibit, capture tools and qs;
# hypridle.conf; the installer, undo and probe in a throwaway home.
../test-brightness.sh || fail=1
../test-caffeine.sh || fail=1
../test-capture.sh || fail=1
../test-wrappers.sh || fail=1
../test-idle.sh || fail=1
../test-install.sh || fail=1
# The cursor theme is shared with the desktop (dotfiles/icons/MonoSlate).
python3 ../../../tools/cursors/test-cursors.py || fail=1
# The bundled wallpapers are what gen-wallpapers.py draws.
python3 ../wallpapers/gen-wallpapers.py --check || fail=1

# Hyprland config against the rules extracted from Hyprland's source, then
# its gestures, lid, keys and autostart exercised.
if python3 -c 'import lupa' 2>/dev/null; then
    python3 ../hypr/validate-lua.py ../../dotfiles/hypr/hyprland.lua || fail=1
    python3 ../hypr/test-hypr.py || fail=1
else
    echo "skip    Hyprland config checks (pip install lupa)"
fi

run state state_check.qml
run bar bar.qml
run launcher launcher.qml
run launcher-search launcher.qml te
run launcher-calc launcher.qml '2^10*3'
run launcher-clipboard clipboard.qml
run launcher-wallpapers wallpapers.qml
run wallpaper-logic wallpaper_check.qml '' 6000
run launcher-actions launcher.qml game
run launcher-web launcher.qml 'gentoo wiki'
run launcher-logic launcher_check.qml
run notifications notifications.qml
run notify-logic notify_check.qml
run osd osd.qml
run schedule-logic schedule_check.qml
run island-logic island_check.qml '' 5000
run burnin-logic burnin_check.qml '' 1200
run laptop-logic laptop_check.qml '' 2600
run gesture-logic gesture_check.qml '' 1200
run overview-logic overview_check.qml '' 3800
for s in open mid drag empty classic; do run "overview-$s" overview.qml "${s/open/}" 1500; done
for s in rest activity osd caps track peek popups center dashboard launcher session fullscreen \
         brightness kbd battery-plug battery-low battery-critical profile; do
    run "island-$s" surface.qml "$s"
done
run mascot mascot.qml
run session session.qml
run session-armed session.qml armed
for c in appearance oled typography animation bar launcher dashboard overview notifications osd desktop media weather telemetry about; do run "settings-$c" settings.qml "$c"; done
for s in overview audio network media power display system; do run "dashboard-$s" dashboard.qml "$s"; done

echo "screenshots: $OUT"
exit $fail
