#!/usr/bin/env bash
# Development check: lint all shell QML and load every preview offscreen.
# Fails on QML syntax errors or any runtime QML warning. Needs PySide6 ≥ 6.8.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
OUT="${TMPDIR:-/tmp}/mono-slate-check"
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

mapfile -t plasmaqml < <(find ../../plasma/plasmoids ../../plasma/kwin ../../plasma/look-and-feel ../../plasma/sddm -name '*.qml')
for f in "${qmlfiles[@]}" "${plasmaqml[@]}"; do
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

python3 ../../plasma/tools/gen-colors.py --check || fail=1
python3 ../../plasma/tools/gen-kvantum.py --check || fail=1
python3 ../../plasma/tools/gen-klassy.py --check || fail=1
python3 ../../plasma/tools/gen-plasmastyle.py --check || fail=1
python3 ../../plasma/tools/gen-plasmoids.py --check || fail=1
if ! log="$(timeout 300 python3 ../../plasma/tools/plasmoid-preview/preview.py --no-png 2>&1)"; then
    echo "FAIL    plasmoids and window switcher"; grep -v '^  ok' <<<"$log" | head -10; fail=1
else
    echo "ok      plasmoids and window switcher"
fi
if ! log="$(timeout 120 ../../plasma/tools/menus-test.sh 2>&1)"; then
    echo "FAIL    plasma/menus.sh"; grep -v '^  ok' <<<"$log" | head -10; fail=1
else
    echo "ok      plasma/menus.sh"
fi
if ! log="$(timeout 300 python3 ../../plasma/tools/theme-preview/preview.py --no-png 2>&1)"; then
    echo "FAIL    splash, logout and SDDM themes"; grep -v '^  ok' <<<"$log" | head -10; fail=1
else
    echo "ok      splash, logout and SDDM themes"
fi
if ! log="$(timeout 120 ../../plasma/tools/theme-test.sh 2>&1)"; then
    echo "FAIL    plasma/theme.sh and sddm.sh"; grep -v '^  ok' <<<"$log" | head -10; fail=1
else
    echo "ok      plasma/theme.sh and sddm.sh"
fi

python3 ../cursors/test-cursors.py || fail=1
# The polish module, with and without the cursor theme linked.
if python3 -c 'import lupa' 2>/dev/null; then
    home="$(mktemp -d)"; mkdir -p "$home/.icons"; ln -s "$PWD/../../dotfiles/icons/MonoSlate" "$home/.icons/MonoSlate"
    for h in "$HOME" "$home"; do
        what="polish.lua"; [[ "$h" == "$home" ]] && what="polish.lua, cursor theme linked"
        if HOME="$h" python3 ../hypr/validate-lua.py ../../dotfiles/hypr/mono_slate/polish.lua >/dev/null; then
            echo "ok      $what"
        else
            echo "FAIL    $what"; HOME="$h" python3 ../hypr/validate-lua.py ../../dotfiles/hypr/mono_slate/polish.lua | head -5; fail=1
        fi
    done
    rm -r -- "$home"
else
    echo "skip    polish.lua (pip install lupa)"
fi

if command -v node >/dev/null; then
    TZ=Europe/Zagreb node calendar-test.js || fail=1
    node ../../plasma/tools/layout-test.js >/dev/null || { echo "FAIL    panel layout"; fail=1; }
else
    echo "skip    calendar and panel layout tests (node not installed)"
fi

run state state_check.qml
run bar bar.qml
run launcher launcher.qml
run launcher-search launcher.qml te
run launcher-calc launcher.qml '2^10*3'
run launcher-clipboard clipboard.qml
run launcher-wallpapers wallpapers.qml
run launcher-actions launcher.qml game
run launcher-web launcher.qml 'gentoo wiki'
run launcher-logic launcher_check.qml
run notifications notifications.qml
run notify-logic notify_check.qml
run osd osd.qml
run schedule-logic schedule_check.qml
run island-logic island_check.qml '' 5000
for s in rest activity osd caps track peek popups center dashboard launcher session fullscreen; do run "island-$s" surface.qml "$s"; done
run mascot mascot.qml
run session session.qml
run session-armed session.qml armed
for c in appearance typography animation bar launcher dashboard notifications osd desktop media weather telemetry about; do run "settings-$c" settings.qml "$c"; done
for s in overview audio network media power display system; do run "dashboard-$s" dashboard.qml "$s"; done

echo "screenshots: $OUT"
exit $fail
