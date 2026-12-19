pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "fuzzy.js" as Fuzzy

// Clipboard history from cliphist (the store your clip watcher already
// fills via `wl-paste --watch cliphist store`). Listed fresh each time the
// launcher opens in clipboard mode; never polled.
//
// Rows: { kind: "clip", line, id, name, detail, image, thumb }
//   line   the original `cliphist list` line, fed back to cliphist on stdin
//          (same as the previous wofi picker), so ids never get re-parsed.
Singleton {
    id: root

    property var entries: []
    property bool loading: lister.running
    property bool available: true
    // id -> file:// path of a decoded image thumbnail.
    property var thumbs: ({})

    readonly property string thumbDir: Quickshell.cachePath("clipboard")

    function refresh() {
        if (!lister.running) lister.running = true;
        // Keep the thumbnail cache bounded.
        Quickshell.execDetached(["sh", "-c", 'find "$1" -type f -mtime +7 -delete 2>/dev/null', "_", thumbDir]);
    }

    function search(query: string): var {
        const q = query.trim().toLowerCase();
        if (q === "") return entries;
        return entries
            .map(e => ({ e, s: Fuzzy.score(q, e.name.toLowerCase(), true) || (e.name.toLowerCase().indexOf(q) >= 0 ? 1 : 0) }))
            .filter(x => x.s > 0)
            .sort((a, b) => b.s - a.s)
            .map(x => x.e);
    }

    // Copy the entry back to the clipboard (bytes intact, images included).
    function copy(row) {
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist decode | wl-copy', "_", row.line]);
    }

    function remove(row) {
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "_", row.line]);
        entries = entries.filter(e => e.id !== row.id);
    }

    // Decode image entries to small cache files, one at a time, on demand.
    property var _queue: []
    function requestThumb(row) {
        if (!row.image || row.id in thumbs || _queue.some(r => r.id === row.id)) return;
        _queue = _queue.concat([row]);
        _next();
    }
    function _next() {
        if (decoder.running || _queue.length === 0) return;
        const row = _queue[0];
        _queue = _queue.slice(1);
        decoder.pendingId = row.id;
        decoder.out = `${thumbDir}/${row.id}.${row.ext}`;
        decoder.command = ["sh", "-c", 'mkdir -p "$(dirname "$2")" && printf "%s\\n" "$1" | cliphist decode > "$2"',
                           "_", row.line, decoder.out];
        decoder.running = true;
    }

    // "[[ binary data 123 KiB png 1920x1080 ]]" → metadata.
    function parse(line) {
        const tab = line.indexOf("\t");
        if (tab < 0) return null;
        const id = line.slice(0, tab);
        const preview = line.slice(tab + 1);
        const bin = preview.match(/^\[\[ binary data (.+?) (\w+) (\d+x\d+) \]\]$/);
        if (bin) {
            return { kind: "clip", line, id, image: true, ext: bin[2],
                     name: "Image " + bin[3].replace("x", "×"),
                     detail: bin[2].toUpperCase() + "  ·  " + bin[1] };
        }
        const text = preview.replace(/\s+/g, " ").trim();
        const isLink = /^https?:\/\/\S+$/.test(text);
        return { kind: "clip", line, id, image: false, ext: "",
                 name: text.length > 140 ? text.slice(0, 140) + "…" : text,
                 detail: isLink ? "LINK" : "TEXT", link: isLink };
    }

    Process {
        id: lister
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = text.split("\n").filter(l => l.length > 0).map(root.parse).filter(e => e);
            }
        }
        onExited: code => { root.available = code === 0 || root.entries.length > 0; }
    }

    Process {
        id: decoder
        property string pendingId
        property string out
        onExited: code => {
            if (code === 0) {
                const t = Object.assign({}, root.thumbs);
                t[pendingId] = "file://" + out;
                root.thumbs = t;
            }
            root._next();
        }
    }
}
