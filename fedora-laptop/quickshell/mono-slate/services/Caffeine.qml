pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Thin wrapper over the existing caffeine supervisor script
// (elogind-inhibit + PID file + flock). The script remains the single source
// of truth, so Waybar and the shell always agree on the state.
Singleton {
    id: root

    readonly property string script: Config.behavior.caffeineScript
    property bool active: false
    property bool available: true
    property bool busy: toggleProc.running

    function toggle() {
        if (!available || toggleProc.running) return;
        toggleProc.running = true;
    }

    function refresh() {
        if (!statusProc.running) statusProc.running = true;
    }

    Process {
        id: statusProc

        command: [root.script, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.active = JSON.parse(text).class === "awake";
                    root.available = true;
                } catch (e) {
                    root.available = false;
                }
            }
        }
        onExited: code => { if (code !== 0) root.available = false; }
    }

    Process {
        id: toggleProc

        command: [root.script, "toggle"]
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") console.warn("[mono-slate] caffeine:", text.trim())
        }
        onExited: root.refresh()
    }

    // The script's PID file changes whenever the inhibitor starts or stops
    // (from here, Waybar or a terminal): re-check right away. A slow timer
    // catches a supervisor killed without cleanup.
    FileView {
        // Same location the script uses; without XDG_RUNTIME_DIR the timer covers it.
        path: Quickshell.env("XDG_RUNTIME_DIR") ? Quickshell.env("XDG_RUNTIME_DIR") + "/waybar-caffeine.pid" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: root.refresh()
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
