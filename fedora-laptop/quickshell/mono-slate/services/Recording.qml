pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen recording state, read from the PID file that mono-slate-record
// (bin/, linked into ~/.local/bin by install.sh) maintains
// (line 1: wf-recorder pid, line 2: output file). Watched, not polled:
// creating/deleting the file updates the bar immediately.
// Stopping goes through the same script, so its graceful finalisation and
// notifications are the same as with Super + Print.
Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/mono-slate"
    readonly property string toggleScript: Quickshell.env("HOME") + "/.local/bin/mono-slate-record"

    property bool active: false
    property int pid: 0
    // Where the recorder's process name is read from (overridable in previews).
    property string commPath: pid > 0 ? "/proc/" + pid + "/comm" : ""
    property string file: ""
    property double startedAt: 0
    property int elapsed: 0                  // seconds
    readonly property bool busy: toggler.running

    function toggle() { if (!toggler.running) toggler.running = true; }

    function format(s) {
        const m = Math.floor(s / 60), sec = s % 60;
        return (m >= 60 ? Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0") : String(m)) + ":" + String(sec).padStart(2, "0");
    }

    // Recording_YYYY-MM-DD_HH-MM-SS_<ns>.mp4 → start time (local).
    function startFromName(path) {
        const m = path.match(/Recording_(\d{4})-(\d{2})-(\d{2})_(\d{2})-(\d{2})-(\d{2})/);
        return m ? new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +m[6]).getTime() : Date.now();
    }

    // The watch needs the folder to exist (inotify can't watch a missing
    // directory), so create it before pointing the FileView at it.
    property bool dirReady: false
    Process {
        running: true
        command: ["mkdir", "-p", root.stateDir]
        onExited: root.dirReady = true
    }

    FileView {
        id: pidFile
        path: root.dirReady ? root.stateDir + "/wf-recorder.pid" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const lines = text().split("\n");
            root.pid = parseInt(lines[0]) || 0;
            root.file = lines[1] || "";
            root.startedAt = root.startFromName(root.file);
            // The script only writes the file after wf-recorder started;
            // confirm it's still alive (it can die without cleanup).
            alive.reload();
        }
        onLoadFailed: {
            root.active = false;
            root.pid = 0;
        }
    }

    FileView {
        id: alive
        path: root.commPath
        printErrors: false
        onLoaded: root.active = text().trim() === "wf-recorder"
        onLoadFailed: root.active = false
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        triggeredOnStart: true
        onTriggered: {
            root.elapsed = Math.max(0, Math.floor((Date.now() - root.startedAt) / 1000));
            // Catch a recorder that died without removing its PID file.
            if (root.elapsed % 5 === 0) alive.reload();
        }
    }

    Process {
        id: toggler
        command: [root.toggleScript]
        onExited: pidFile.reload()
    }
}
