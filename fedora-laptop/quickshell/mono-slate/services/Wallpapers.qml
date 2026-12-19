pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import "fuzzy.js" as Fuzzy

// Wallpaper picker data. The folder and current wallpaper come from
// waypaper's config (your existing setup); `wallpaper.folder` in settings
// overrides the folder. Applying goes through `waypaper --wallpaper`, so
// waypaper's own restore at login keeps working; plain `awww img` is the
// fallback when waypaper isn't available.
//
// Rows: { kind: "wallpaper", path, name, detail }
Singleton {
    id: root

    property var entries: []
    property string current: ""
    property string waypaperFolder: ""
    property bool loading: lister.running

    readonly property string home: Quickshell.env("HOME")
    readonly property string folder: {
        const f = Config.wallpaper.folder !== "" ? Config.wallpaper.folder
                : waypaperFolder !== "" ? waypaperFolder
                : "~/.local/share/mono-slate/wallpapers/static";
        return expand(f);
    }

    function expand(p) { return p.startsWith("~") ? home + p.slice(1) : p; }

    function refresh() {
        waypaperConf.reload();
        if (!lister.running) lister.running = true;
    }

    function search(query: string): var {
        const q = query.trim().toLowerCase();
        if (q === "") return entries;
        return entries
            .map(e => ({ e, s: Fuzzy.score(q, e.name.toLowerCase()) }))
            .filter(x => x.s > 0)
            .sort((a, b) => b.s - a.s)
            .map(x => x.e);
    }

    function apply(row) {
        if (!row) return;
        current = row.path;
        Quickshell.execDetached(["sh", "-c",
            'waypaper --wallpaper "$1" >/dev/null 2>&1 || awww img "$1"', "_", row.path]);
    }

    // ~/.config/waypaper/config.ini: [Settings] folder = …, wallpaper = …
    FileView {
        id: waypaperConf
        path: (Quickshell.env("XDG_CONFIG_HOME") || root.home + "/.config") + "/waypaper/config.ini"
        printErrors: false
        onLoaded: {
            for (const line of text().split("\n")) {
                const m = line.match(/^\s*(folder|wallpaper)\s*=\s*(.*?)\s*$/);
                if (!m) continue;
                if (m[1] === "folder") root.waypaperFolder = m[2];
                else root.current = root.expand(m[2]);
            }
        }
    }

    Process {
        id: lister
        // Images directly in the folder (symlinks followed), sorted by name.
        command: ["sh", "-c", 'find -L "$1" -maxdepth 1 -type f \\( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" -o -iname "*.gif" -o -iname "*.bmp" \\) 2>/dev/null | sort -f', "_", root.folder]
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = text.split("\n").filter(l => l.length > 0).map(p => {
                    const file = p.slice(p.lastIndexOf("/") + 1);
                    const dot = file.lastIndexOf(".");
                    return { kind: "wallpaper", path: p, name: dot > 0 ? file.slice(0, dot) : file,
                             detail: (dot > 0 ? file.slice(dot + 1) : "").toUpperCase() };
                });
            }
        }
    }
}
