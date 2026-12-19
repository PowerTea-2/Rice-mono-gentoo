pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Recent screen recordings from the folder mono-slate-record writes to
// (~/Videos/Recordings by default). Listed when the Media section opens and
// after a recording stops; never polled.
//
// Items: { path, name, size (bytes), time (ms) }
Singleton {
    id: root

    property var items: []
    readonly property string folder: {
        const f = Config.recording.folder;
        return f.startsWith("~") ? Quickshell.env("HOME") + f.slice(1) : f;
    }

    function refresh() { if (!lister.running) lister.running = true; }

    function open(item) { Quickshell.execDetached(["xdg-open", item.path]); }
    function openFolder() { Quickshell.execDetached(["xdg-open", folder]); }

    // To the desktop trash when gio is available, otherwise deleted.
    function remove(item) {
        Quickshell.execDetached(["sh", "-c", 'gio trash "$1" 2>/dev/null || rm -f -- "$1"', "_", item.path]);
        items = items.filter(i => i.path !== item.path);
    }

    function formatSize(b) {
        return b >= 1073741824 ? (b / 1073741824).toFixed(1) + " GB"
             : b >= 1048576 ? Math.round(b / 1048576) + " MB"
             : Math.max(1, Math.round(b / 1024)) + " KB";
    }

    Connections {
        target: ShellState
        function onDashboardSectionChanged() { if (ShellState.dashboardOpen && ShellState.dashboardSection === "media") root.refresh(); }
        function onDashboardOpenChanged() { if (ShellState.dashboardOpen && ShellState.dashboardSection === "media") root.refresh(); }
    }
    // A finished recording appears without reopening the panel.
    Connections {
        target: Recording
        function onActiveChanged() { if (!Recording.active) refreshLater.restart(); }
    }
    Timer { id: refreshLater; interval: 1500; onTriggered: root.refresh() }

    Process {
        id: lister
        command: ["sh", "-c", 'find "$1" -maxdepth 1 -type f \\( -iname "*.mp4" -o -iname "*.mkv" -o -iname "*.webm" -o -iname "*.mov" \\) -printf "%T@\\t%s\\t%p\\n" 2>/dev/null | sort -rn | head -n "$2"',
                  "_", root.folder, String(Math.max(1, Config.recording.listCount))]
        stdout: StdioCollector {
            onStreamFinished: {
                root.items = text.split("\n").filter(l => l.length > 0).map(l => {
                    const [t, size, path] = l.split("\t");
                    return { path, name: path.slice(path.lastIndexOf("/") + 1), size: +size, time: Math.round(+t * 1000) };
                });
            }
        }
    }
}
