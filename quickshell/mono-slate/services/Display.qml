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
    Component.onCompleted: sync()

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
