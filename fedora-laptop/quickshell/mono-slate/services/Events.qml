pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import "ical.js" as ICal
import "holidays.js" as Holidays

// Calendar events for the dashboard: Croatian public holidays and
// observances (computed offline) plus your own events from the local
// .ics folder that vdirsyncer syncs and khal edits (one subfolder per
// calendar). Read when the dashboard opens, at most every 30 s; nothing is
// polled while it's closed.
//
// Day items: { title, time, allDay, kind: "holiday"|"observance"|"event",
//              calendar, location, start }
Singleton {
    id: root

    property var events: []          // parsed VEVENTs
    property int revision: 0         // bumps when events change
    property bool folderFound: false
    property double lastRead: 0

    readonly property string folder: {
        const p = Config.calendar.path;
        return p.startsWith("~") ? Quickshell.env("HOME") + p.slice(1) : p;
    }

    function refresh() {
        if (reader.running || Date.now() - lastRead < 30000) return;
        lastRead = Date.now();
        reader.running = true;
    }

    // Parse concatenated .ics text (also used by the preview).
    function ingest(text) {
        events = ICal.parse(text, folder);
        revision++;
    }

    function key(d) {
        return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
    }

    // { "YYYY-MM-DD": [items...] } for local days in [from, to).
    function range(from: date, to: date): var {
        const map = {};
        const a = new Date(from.getFullYear(), from.getMonth(), from.getDate());
        const b = new Date(to.getFullYear(), to.getMonth(), to.getDate());
        const add = (d, item) => {
            const k = key(d);
            (map[k] = map[k] || []).push(item);
        };

        if (Config.calendar.holidays || Config.calendar.observances) {
            for (let y = a.getFullYear(); y <= b.getFullYear(); y++) {
                for (const h of Holidays.forYear(y, Config.calendar.holidays, Config.calendar.observances)) {
                    if (h.date >= a && h.date < b)
                        add(h.date, { title: h.name, time: "", allDay: true, kind: h.kind, calendar: "", location: "", start: h.date.getTime() });
                }
            }
        }

        if (Config.calendar.events) {
            const push = (ev, t) => {
                const s = new Date(t);
                const e = new Date(t + Math.max(ev.end - ev.start, 1) - 1);
                const item = { title: ev.summary || "(untitled)", allDay: ev.allDay,
                               time: ev.allDay ? "" : Qt.formatTime(s, "HH:mm"),
                               kind: "event", calendar: ev.calendar, location: ev.location, start: t };
                // Multi-day events appear on every day they cover.
                for (let d = new Date(s.getFullYear(), s.getMonth(), s.getDate()); d <= e && d < b; d.setDate(d.getDate() + 1))
                    if (d >= a) add(new Date(d), item);
            };
            for (const ev of events) ICal.expand(ev, a.getTime(), b.getTime(), push);
        }

        const rank = { holiday: 0, observance: 1, event: 2 };
        for (const k in map)
            map[k].sort((x, y) => (y.allDay - x.allDay) || (rank[x.kind] - rank[y.kind]) || (x.start - y.start));
        return map;
    }

    // First day after `from` (within `days`) that has something; null if none.
    function next(from: date, days: int): var {
        const start = new Date(from.getFullYear(), from.getMonth(), from.getDate() + 1);
        const map = range(start, new Date(start.getFullYear(), start.getMonth(), start.getDate() + days));
        const keys = Object.keys(map).sort();
        return keys.length ? { key: keys[0], items: map[keys[0]] } : null;
    }

    Connections {
        target: ShellState
        function onDashboardOpenChanged() { if (ShellState.dashboardOpen) root.refresh(); }
    }
    Component.onCompleted: refresh()

    // Every .ics under the folder (symlinks followed), each preceded by a
    // marker line naming the file so events know their calendar.
    Process {
        id: reader
        command: ["sh", "-c", '[ -d "$1" ] || exit 3; find -L "$1" -type f -name "*.ics" -size -2M -exec awk \'FNR==1{print "X-MONO-FILE:" FILENAME} {print}\' {} +', "_", root.folder]
        stdout: StdioCollector {
            onStreamFinished: root.ingest(text)
        }
        onExited: code => { root.folderFound = code !== 3; }
    }
}
