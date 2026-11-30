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

    // The inhibitor can also be toggled from Waybar during migration, and it
    // can die externally, so re-sync occasionally. The script is cheap.
    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
