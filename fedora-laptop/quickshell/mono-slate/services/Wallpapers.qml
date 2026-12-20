pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import "fuzzy.js" as Fuzzy

// Wallpaper picker data and the wallpaper in use. The shell draws the
// wallpaper itself (panels/desktop/Wallpaper.qml), so nothing else needs
// installing; the choice is kept in settings (`wallpaper.path`, empty for
// true black).
//
// The picker lists true black, your pictures (`wallpaper.folder`, else
// ~/Pictures/Wallpapers) and the MONO SLATE ones in this checkout
// (dotfiles/wallpapers).
//
// Rows: { kind: "wallpaper", path, name, detail }; path "" is black.
Singleton {
    id: root

    property var entries: [black]
    property bool loading: lister.running

    readonly property string home: Quickshell.env("HOME")
    readonly property string current: expand(Config.wallpaper.path)
    readonly property string folder: expand(Config.wallpaper.folder !== "" ? Config.wallpaper.folder
                                                                           : "~/Pictures/Wallpapers")
    // dotfiles/wallpapers beside the shell (the lister resolves the link).
    readonly property string bundled: Quickshell.shellDir + "/../../dotfiles/wallpapers"
    readonly property var black: ({ kind: "wallpaper", path: "", name: "Black", detail: "OLED" })

    function expand(p) { return p.startsWith("~") ? home + p.slice(1) : p; }

    function refresh() {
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
        Config.wallpaper.path = row.path;
    }

    // The lister's output: your pictures, a line "--", then the bundled ones.
    function parse(text: string): var {
        const rows = [black];
        let mine = true;
        for (const p of text.split("\n")) {
            if (p === "--") { mine = false; continue; }
            if (p.length === 0) continue;
            const file = p.slice(p.lastIndexOf("/") + 1);
            const dot = file.lastIndexOf(".");
            rows.push({ kind: "wallpaper", path: p, name: dot > 0 ? file.slice(0, dot) : file,
                        detail: mine ? (dot > 0 ? file.slice(dot + 1) : "").toUpperCase() : "MONO SLATE" });
        }
        return rows;
    }

    Process {
        id: lister
        // Images directly in each folder (links followed), sorted by name,
        // with the folder's real path so the same picture keeps one name.
        command: ["sh", "-c",
            'list() { d=$(cd -P "$1" 2>/dev/null && pwd -P) || return 0; '
            + 'find -L "$d" -maxdepth 1 -type f \\( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" '
            + '-o -iname "*.webp" -o -iname "*.gif" -o -iname "*.bmp" \\) 2>/dev/null | sort -f; }; '
            + 'list "$1"; echo --; list "$2"', "_", root.folder, root.bundled]
        stdout: StdioCollector {
            onStreamFinished: root.entries = root.parse(text)
        }
    }
}
