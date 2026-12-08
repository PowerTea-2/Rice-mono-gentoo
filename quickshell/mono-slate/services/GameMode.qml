pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Game mode: turns off Hyprland's animations, blur and shadows (and
// optionally gaps) for the session, and silences notification popups.
// Applied at runtime with `hyprctl eval` (Hyprland's Lua config), nothing
// is written to your config. Turning it off runs `hyprctl reload`, which
// restores exactly what the config says. The state persists, and is
// re-applied when Hyprland reloads its config while game mode is on.
Singleton {
    id: root

    readonly property bool active: Config.gameMode.enabled
    property string error: ""

    readonly property string luaOn: "hl.config({ animations = { enabled = false }, "
        + "decoration = { blur = { enabled = false }, shadow = { enabled = false } }"
        + (Config.gameMode.noGaps ? ", general = { gaps_in = 0, gaps_out = 0 }" : "")
        + " })"

    function set(on: bool) { Config.gameMode.enabled = on; }
    function toggle() { set(!active); }

    function apply(changed: bool) {
        if (active) run(["hyprctl", "eval", luaOn]);
        else if (changed) run(["hyprctl", "reload"]);
    }

    function run(cmd) {
        if (proc.running) { proc.pending = cmd; return; }
        proc.command = cmd;
        proc.running = true;
    }

    onActiveChanged: apply(true)
    // Options changed while on: reload (restores the config), and the
    // configreloaded handler below applies the new set.
    onLuaOnChanged: if (active) run(["hyprctl", "reload"])
    Component.onCompleted: apply(false)

    // A config reload (file saved, `hyprctl reload`) resets the options;
    // put game mode back on top. Our own reload only happens when turning
    // it off, so this never loops.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && root.active) root.apply(false);
        }
    }

    Process {
        id: proc
        property var pending: null
        stdout: StdioCollector {
            onStreamFinished: {
                const reply = text.trim();
                root.error = reply === "" || reply === "ok" ? "" : reply;
                if (root.error !== "") console.warn("[mono-slate] game mode:", reply);
            }
        }
        onExited: {
            if (pending) {
                const next = pending;
                pending = null;
                root.run(next);
            }
        }
    }
}
