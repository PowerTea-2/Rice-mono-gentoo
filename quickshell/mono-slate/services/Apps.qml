pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import "fuzzy.js" as Fuzzy
import "calc.js" as Calc

// Application index, search and launch, backed by Quickshell's DesktopEntries
// (XDG .desktop scanning with live updates). Usage is persisted to
// $XDG_STATE_HOME/mono-slate/launcher.json to rank frequently and recently
// used apps first.
//
// Result rows are plain objects:
//   { kind: "app",     entry, name, detail, icon, recent }
//   { kind: "calc",    name, detail, value }
//   { kind: "command", name, detail, command }
Singleton {
    id: root

    readonly property string statePath: {
        const xdg = Quickshell.env("XDG_STATE_HOME");
        const base = xdg && xdg.length > 0 ? xdg : Quickshell.env("HOME") + "/.local/state";
        return base + "/mono-slate/launcher.json";
    }

    // Pre-lowercased search fields, rebuilt only when the app set changes.
    readonly property var index: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && e.name !== "")
        .map(e => ({
            entry: e,
            name: e.name.toLowerCase(),
            generic: (e.genericName || "").toLowerCase(),
            keywords: (e.keywords || []).join(" ").toLowerCase(),
            id: e.id.toLowerCase(),
            comment: (e.comment || "").toLowerCase(),
        }))
        .sort((a, b) => a.name.localeCompare(b.name))

    readonly property int count: index.length

    // ── Usage (frecency) ───────────────────────────────────────────────────
    // Launch count decayed by age: halves after one week.
    function frecencyOf(u): real {
        return u ? u.count / (1 + (Date.now() - u.last) / 604800000) : 0;
    }

    function frecency(id: string): real { return frecencyOf(store.apps[id]); }

    function recordLaunch(id: string) {
        const data = Object.assign({}, store.apps);
        const u = data[id] || { count: 0, last: 0 };
        data[id] = { count: u.count + 1, last: Date.now() };

        // Keep the file small: drop the least valuable entries beyond 200.
        const ids = Object.keys(data);
        if (ids.length > 200) {
            ids.sort((a, b) => frecencyOf(data[a]) - frecencyOf(data[b]));
            for (const k of ids.slice(0, ids.length - 200)) delete data[k];
        }
        store.apps = data;
    }

    // ── Rows ───────────────────────────────────────────────────────────────
    function appRow(item, recent) {
        const e = item.entry;
        return {
            kind: "app",
            entry: e,
            name: e.name,
            detail: e.genericName && e.genericName !== e.name ? e.genericName : (e.comment || ""),
            icon: e.icon,
            recent: recent,
        };
    }

    function search(query: string): var {
        const q = query.trim().toLowerCase();
        const limit = Math.max(5, Config.launcher.maxResults);

        // ">cmd" runs a shell command.
        if (q.startsWith(">")) {
            const cmd = query.trim().slice(1).trim();
            return cmd === "" ? [] : [{ kind: "command", name: cmd, detail: "Run command", command: cmd }];
        }

        if (q === "") {
            const recents = index
                .map(it => ({ it, f: frecency(it.entry.id) }))
                .filter(x => x.f > 0)
                .sort((a, b) => b.f - a.f)
                .slice(0, Config.launcher.recentCount)
                .map(x => x.it);
            const recentSet = new Set(recents);
            const rest = index.filter(it => !recentSet.has(it));
            return recents.map(it => appRow(it, true))
                .concat(rest.slice(0, limit).map(it => appRow(it, false)));
        }

        const rows = [];

        const value = Calc.evaluate(q);
        if (value !== null) {
            const text = Calc.format(value);
            rows.push({ kind: "calc", name: text, detail: query.trim() + " =", value: text });
        }

        const scored = [];
        for (const it of index) {
            const s = Math.max(
                Fuzzy.score(q, it.name),
                Fuzzy.score(q, it.generic, true) * 0.7,
                Fuzzy.score(q, it.keywords, true) * 0.6,
                Fuzzy.score(q, it.id, true) * 0.5,
                Fuzzy.score(q, it.comment, true) * 0.3);
            if (s > 0) scored.push({ it, s: s + Math.min(60, frecency(it.entry.id) * 12) });
        }
        scored.sort((a, b) => b.s - a.s || a.it.name.localeCompare(b.it.name));
        for (const x of scored.slice(0, limit)) rows.push(appRow(x.it, false));
        return rows;
    }

    // ── Actions ────────────────────────────────────────────────────────────
    // Returns true when the launcher should close.
    function activate(row): bool {
        if (!row) return false;
        if (row.kind === "app") {
            const e = row.entry;
            if (e.runInTerminal) {
                Quickshell.execDetached({
                    command: Config.launcher.terminal.concat(e.command),
                    workingDirectory: e.workingDirectory,
                });
            } else {
                e.execute();
            }
            recordLaunch(e.id);
            return true;
        }
        if (row.kind === "calc") {
            // Clipboard writes work while a shell surface has focus (the launcher does).
            Quickshell.clipboardText = row.value;
            return true;
        }
        if (row.kind === "command") {
            Quickshell.execDetached(["sh", "-c", row.command]);
            return true;
        }
        return false;
    }

    FileView {
        path: root.statePath
        printErrors: false
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error !== FileViewError.FileNotFound) console.warn("[mono-slate] launcher state unreadable; starting fresh"); }

        JsonAdapter {
            id: store

            // desktop entry id -> { count, last (ms since epoch) }
            property var apps: ({})
        }
    }
}
