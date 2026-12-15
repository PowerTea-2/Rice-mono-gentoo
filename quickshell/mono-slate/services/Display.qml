pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Display information (Hyprland IPC) and night light (hyprsunset).
//
// Night light: the shell owns a hyprsunset process while enabled; colour
// temperature changes go through hyprsunset's IPC (`hyprctl hyprsunset
// temperature N`) so they apply without restarting it. If a hyprsunset is
// already running outside the shell, it is driven over IPC and never killed.
// The on/off state and temperature persist in settings.json.
//
// Schedule (optional): on at one time, off at another. It acts once per
// switch time, so turning night light on or off by hand holds until the next
// one, across restarts too; a switch time missed while the shell wasn't
// running is caught up on start.
Singleton {
    id: root

    // ── Monitors ───────────────────────────────────────────────────────────
    // Raw Hyprland monitor objects (lastIpcObject: width, height,
    // refreshRate, scale, vrr, currentFormat, availableModes, ...).
    readonly property var monitors: Hyprland.monitors.values

    function refreshMonitors() { Hyprland.refreshMonitors(); }

    function describeMode(o) {
        if (!o || !o.width) return "";
        return `${o.width}×${o.height} @ ${Number(o.refreshRate).toFixed(2)} Hz`;
    }

    // ── Night light ────────────────────────────────────────────────────────
    readonly property bool nightLight: Config.display.nightLight
    readonly property int temperature: Math.max(1000, Math.min(6500, Config.display.nightLightTemperature))
    readonly property int minTemperature: 2500
    readonly property int maxTemperature: 6500
    property bool external: false           // a hyprsunset we didn't start
    property string error: ""

    function setNightLight(on: bool) {
        error = "";
        Config.display.nightLight = on;
    }

    function setTemperature(k: int) {
        Config.display.nightLightTemperature = Math.round(k / 50) * 50;
    }

    onNightLightChanged: sync()
    onTemperatureChanged: if (nightLight) applyDebounce.restart()
    Component.onCompleted: { sync(); queueCheck(); }

    // ── Schedule ───────────────────────────────────────────────────────────
    readonly property bool scheduled: Config.display.nightLightSchedule
    readonly property int scheduleFrom: minutesOf(Config.display.nightLightFrom)
    readonly property int scheduleTo: minutesOf(Config.display.nightLightTo)
    readonly property bool scheduleValid: scheduleFrom >= 0 && scheduleTo >= 0 && scheduleFrom !== scheduleTo
    // "ON AT 20:00" / "OFF AT 07:00": the schedule's next move, "" if none.
    readonly property string scheduleNote: !scheduled || !scheduleValid ? ""
        : nightLight ? "OFF AT " + hhmm(scheduleTo) : "ON AT " + hhmm(scheduleFrom)

    // "H:MM" or "HH:MM" (24 h) → minutes after midnight; -1 if malformed.
    function minutesOf(s: string): int {
        const m = /^(\d{1,2}):(\d{2})$/.exec(String(s).trim());
        if (!m) return -1;
        const h = Number(m[1]), min = Number(m[2]);
        return h < 24 && min < 60 ? h * 60 + min : -1;
    }

    function hhmm(minutes: int): string {
        return String(Math.floor(minutes / 60)).padStart(2, "0") + ":" + String(minutes % 60).padStart(2, "0");
    }

    // Switching the schedule on, or changing its times, applies it now.
    function setSchedule(on: bool) {
        Config.display.nightLightScheduleApplied = 0;
        Config.display.nightLightSchedule = on;
        queueCheck();
    }

    // Malformed times are ignored; good ones are stored as "HH:MM".
    function setScheduleTimes(from: string, to: string) {
        const f = minutesOf(from), t = minutesOf(to);
        if (f >= 0) Config.display.nightLightFrom = hhmm(f);
        if (t >= 0) Config.display.nightLightTo = hhmm(t);
        Config.display.nightLightScheduleApplied = 0;
        queueCheck();
    }

    // Checked just after a change rather than during it, so a settings file
    // being read in (several values at once) is seen whole.
    function queueCheck() { Qt.callLater(root.checkNow); }
    function checkNow() { checkSchedule(new Date()); }

    // The latest time today or yesterday at `minutes`, not after `now` (ms).
    function lastAt(now, minutes: int): real {
        const d = new Date(now.getFullYear(), now.getMonth(), now.getDate(), Math.floor(minutes / 60), minutes % 60);
        if (d.getTime() > now.getTime()) d.setDate(d.getDate() - 1);
        return d.getTime();
    }

    // Acts only when a switch time newer than the last one it acted on has
    // passed: on if that was the "on" time, off if it was the "off" time.
    function checkSchedule(now) {
        if (!Config.ready || !scheduled || !scheduleValid) return;
        const on = lastAt(now, scheduleFrom), off = lastAt(now, scheduleTo);
        const latest = Math.max(on, off);
        if (latest <= Config.display.nightLightScheduleApplied) return;
        Config.display.nightLightScheduleApplied = latest;
        setNightLight(latest === on);
    }

    onScheduledChanged: queueCheck()
    onScheduleFromChanged: queueCheck()
    onScheduleToChanged: queueCheck()
    Connections {
        target: Config
        function onReadyChanged() { root.queueCheck(); }
    }

    SystemClock {
        enabled: root.scheduled
        precision: SystemClock.Minutes
        onDateChanged: root.queueCheck()
    }

    function sync() {
        if (nightLight) {
            // Look for an existing hyprsunset first; only spawn our own if none.
            if (!probe.running) probe.running = true;
        } else {
            if (owned.running) owned.running = false;          // SIGTERM restores gamma
            else if (external) ipc.send(["identity"]);
        }
    }

    Process {
        id: probe
        command: ["pgrep", "-x", "hyprsunset"]
        onExited: code => {
            if (!root.nightLight) return;
            root.external = code === 0 && !owned.running;
            if (root.external) ipc.send(["temperature", String(root.temperature)]);
            else if (!owned.running) owned.running = true;
        }
    }

    Process {
        id: owned
        command: ["hyprsunset", "-t", String(root.temperature)]
        stderr: StdioCollector { id: ownedErr }
        onExited: (code, status) => {
            // Exiting while still wanted is a failure worth surfacing.
            if (root.nightLight && !root.external) {
                root.error = "hyprsunset exited (" + code + ")";
                console.warn("[mono-slate] hyprsunset exited:", code, ownedErr.text.trim());
            }
        }
    }

    // Debounced so dragging the slider sends one IPC call per pause.
    Timer {
        id: applyDebounce
        interval: 120
        onTriggered: if (owned.running || root.external) ipc.send(["temperature", String(root.temperature)])
    }

    QtObject {
        id: ipc
        function send(args) {
            if (ipcProc.running) { ipcProc.pending = args; return; }
            ipcProc.command = ["hyprctl", "hyprsunset"].concat(args);
            ipcProc.running = true;
        }
    }

    Process {
        id: ipcProc
        property var pending: null
        stdout: StdioCollector {
            onStreamFinished: {
                const reply = text.trim();
                if (reply !== "" && reply !== "ok") console.warn("[mono-slate] hyprsunset ipc:", reply);
            }
        }
        onExited: {
            if (pending) {
                const next = pending;
                pending = null;
                ipc.send(next);
            }
        }
    }
}
