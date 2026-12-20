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
//   { kind: "action",  id, name, detail, glyph }
//   { kind: "web",     name, detail, url }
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

    // ── Shell actions ──────────────────────────────────────────────────────
    // Matched by name and keywords, listed after apps. Power actions open
    // the session menu on that tile, so they still need confirming there.
    readonly property var actions: [
        { id: "lock",       name: "Lock screen",         keys: "lock hyprlock away",              glyph: Icons.lock },
        { id: "suspend",    name: "Suspend",             keys: "sleep suspend",                   glyph: Icons.sleep },
        { id: "logout",     name: "Log out",             keys: "logout exit session quit",        glyph: Icons.logout },
        { id: "reboot",     name: "Restart",             keys: "reboot restart",                  glyph: Icons.restart },
        { id: "shutdown",   name: "Shut down",           keys: "shutdown poweroff power off",     glyph: Icons.power },
        { id: "caffeine",   name: "Caffeine",            keys: "caffeine awake inhibit idle",     glyph: Icons.coffee },
        { id: "nightlight", name: "Night light",         keys: "night light warm hyprsunset",     glyph: Icons.nightLight },
        { id: "gamemode",   name: "Game mode",           keys: "game mode gaming performance",    glyph: Icons.gamepad },
        { id: "dnd",        name: "Do not disturb",      keys: "dnd do not disturb quiet",        glyph: Icons.bellOff },
        { id: "wallpaper",  name: "Wallpaper",           keys: "wallpaper background picture",    glyph: Icons.wallpaper },
        { id: "clipboard",  name: "Clipboard history",   keys: "clipboard cliphist paste copy",   glyph: Icons.clipboard },
        { id: "dashboard",  name: "Dashboard",           keys: "dashboard overview system stats", glyph: Icons.dashboard },
        { id: "settings",   name: "Shell settings",      keys: "settings preferences mono slate", glyph: Icons.settings },
    ]

    function actionDetail(id: string): string {
        switch (id) {
        case "caffeine": return Caffeine.active ? "On · turn off" : "Off · keep awake";
        case "nightlight": return Display.nightLight ? "On · turn off" : "Off · turn on";
        case "gamemode": return GameMode.active ? "On · restore effects" : "Off · drop animations and blur";
        case "dnd": return Notifications.dnd ? "On · turn off" : "Off · silence popups";
        case "logout": case "reboot": case "shutdown": return "Confirm in the session menu";
        case "wallpaper": return "Pick from your wallpaper folder";
        default: return "Action";
        }
    }

    // Returns true when the launcher should close. Opening another overlay
    // or switching launcher mode replaces the launcher by itself.
    function runAction(id: string): bool {
        switch (id) {
        case "lock": case "suspend": Qt.callLater(() => Session.run(id)); return true;
        case "logout": case "reboot": case "shutdown": ShellState.openSession(id); return false;
        case "caffeine": Caffeine.toggle(); return true;
        case "nightlight": Display.setNightLight(!Display.nightLight); return true;
        case "gamemode": GameMode.toggle(); return true;
        case "dnd": Notifications.toggleDnd(); return true;
        case "wallpaper": ShellState.openLauncher("wallpapers"); return false;
        case "clipboard": ShellState.openLauncher("clipboard"); return false;
        case "dashboard": ShellState.showDashboard("overview"); return false;
        case "settings": ShellState.overlay = "settings"; return false;
        }
        return false;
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

    // Web search (Config.launcher.webSearch, %s = the query): on while the
    // template is an http(s) URL. Nothing leaves the machine until the row
    // is chosen.
    readonly property bool webSearchOn: /^https?:\/\/\S+$/i.test(Config.launcher.webSearch.trim())

    function webRow(query: string): var {
        const tpl = Config.launcher.webSearch.trim();
        const q = query.trim();
        if (q === "" || !webSearchOn) return null;
        const enc = encodeURIComponent(q);
        const url = tpl.indexOf("%s") >= 0 ? tpl.split("%s").join(enc) : tpl + enc;
        const host = tpl.replace(/^https?:\/\/(www\.)?/i, "").replace(/[\/?#].*$/, "");
        return { kind: "web", name: q, detail: "Search the web · " + host, url };
    }

    function search(query: string): var {
        const q = query.trim().toLowerCase();
        const limit = Math.max(5, Config.launcher.maxResults);

        // ">cmd" runs a shell command.
        if (q.startsWith(">")) {
            const cmd = query.trim().slice(1).trim();
            return cmd === "" ? [] : [{ kind: "command", name: cmd, detail: "Run command", command: cmd }];
        }

        // "?query" searches the web straight away.
        if (q.startsWith("?")) {
            const web = webRow(query.trim().slice(1));
            return web ? [web] : [];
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

        // Actions after apps, best match first (a 2-letter query is too
        // vague to offer "Shut down" for).
        if (q.length >= 2) {
            const acts = actions
                .map(a => ({ a, s: Math.max(Fuzzy.score(q, a.name.toLowerCase()), Fuzzy.score(q, a.keys, true) * 0.8) }))
                .filter(x => x.s > 0)
                .sort((x, y) => y.s - x.s)
                .slice(0, 4);
            for (const x of acts)
                rows.push({ kind: "action", id: x.a.id, name: x.a.name, detail: actionDetail(x.a.id), glyph: x.a.glyph });
        }

        // Last: the web, so a query nothing matched is one Enter away from it.
        const web = q.length >= 2 ? webRow(query) : null;
        if (web) rows.push(web);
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
        if (row.kind === "web") {
            Quickshell.execDetached(["xdg-open", row.url]);
            return true;
        }
        if (row.kind === "action") return runAction(row.id);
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
