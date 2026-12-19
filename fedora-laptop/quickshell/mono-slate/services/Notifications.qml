pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Io
import qs.core

// freedesktop notification server, history, popups and Do Not Disturb.
//
// The D-Bus name org.freedesktop.Notifications can have one owner. The server
// is created only while `Config.notifications.server` is true, so SwayNC keeps
// working until you switch (mono-slate-shell use-notifications).
//
// Quickshell's server is a process-wide singleton: once created it keeps the
// name until the shell exits, and if another daemon holds the name it takes
// over automatically when that daemon quits. So "switch back to SwayNC"
// means: disable, restart the shell, start SwayNC (mono-slate-shell use-swaync).
//
// Popups hide after their timeout but the notification stays in history
// (tracked, so its actions keep working) until it's dismissed or cleared,
// like SwayNC's control center. `transient` notifications skip history.
//
// A new notification takes the place of older ones from the same app that
// say the same thing, so neither the popups nor the history fill up:
//   · the same stack tag (x-dunst-stack-tag, x-canonical-private-synchronous,
//     synchronous), as dunst and notify-osd do (volume and brightness scripts);
//   · now playing: a notification naming the track a player is on replaces
//     the app's previous one (players often send a new one per track);
//   · the same summary and body: shown once, with a repeat count.
Singleton {
    id: root

    readonly property bool serverEnabled: Config.notifications.server
    // Quickshell doesn't expose whether registration succeeded, so ownership
    // is inferred: enabled, created, and no SwayNC running to hold the name.
    readonly property bool serverActive: loader.item !== null && !swayncRunning
    property bool swayncRunning: false

    function checkConflict() { if (!swayncCheck.running) swayncCheck.running = true; }
    readonly property bool dnd: Config.notifications.dnd
    // Popups held back: Do Not Disturb, or game mode with silencing on.
    readonly property bool quiet: dnd || (GameMode.active && Config.gameMode.silenceNotifications)

    // Newest first. A `var` array on purpose: the JS garbage collector traces
    // it (it does not trace list<QtObject>), which keeps parentless entries
    // alive exactly as long as they're listed or displayed.
    property var entries: []
    // `_rev` bumps whenever any entry's popup flag changes, since a binding
    // over `entries` alone wouldn't notice changes inside the entries.
    property int _rev: 0
    readonly property var popups: { _rev; return entries.filter(e => e.popup); }
    readonly property int count: entries.length
    // Entries that arrived since the center was last opened. Counted from
    // the history itself, so a replaced or dismissed notification stops
    // counting.
    readonly property int unread: {
        let n = 0;
        for (const e of entries) if (e.created > _readAt) n++;
        return n;
    }
    property double _readAt: 0
    // The bar's badge turns accent only for these.
    readonly property bool unreadCritical: entries.some(e => e.critical && e.created > _readAt)

    function setDnd(on: bool) { Config.notifications.dnd = on; }
    function toggleDnd() { setDnd(!dnd); }
    function markRead() { _readAt = Date.now(); }

    function dismiss(entry) {
        if (!entry) return;
        if (entry.alive) entry.notification.dismiss();
        remove(entry);
    }

    function clearAll() {
        const old = entries.slice();
        entries = [];
        for (const e of old) {
            if (e.alive) e.notification.dismiss();
            release(e);
        }
    }

    // Quiet (DND, game mode) lets only critical ones through; track popups
    // can be turned off.
    function wantsPopup(entry) {
        return (!quiet || entry.critical) && (Config.notifications.trackPopups || !entry.nowPlaying);
    }

    // Hide every popup (Super+Ctrl+N, middle-click on the bell); they stay
    // in history.
    function hideAll() { for (const e of popups) hidePopup(e); }

    function hidePopup(entry) {
        if (!entry || !entry.popup) return;
        entry.popup = false;
        entry.hovered = false;
        if (entry.alive && entry.notification.transient) dismiss(entry);
    }

    function invoke(entry, action) {
        if (!entry || !action) return;
        const resident = entry.alive && entry.notification.resident;
        action.invoke();
        if (!resident) dismiss(entry);
        else hidePopup(entry);
    }

    function remove(entry) {
        entries = entries.filter(e => e !== entry);
        release(entry);
    }

    // Entries are never destroyed explicitly. A destroyed QObject turns every
    // var that points at it into null *without* a change signal, so any card
    // still holding it (exit animation, view not yet updated) breaks. Entries
    // are created without a parent (JavaScript ownership) instead: the garbage
    // collector frees one only after the last reference to it is gone.
    function release(entry) {
        entry.popup = false;
        entry.hovered = false;
    }

    // Replaced by a newer notification: the sender sees this one expire.
    function retire(entry) {
        if (entry.alive) entry.notification.expire();
        release(entry);
    }

    // Popup timeout in ms; 0 keeps it up. Critical notifications stay until
    // acted on (spec recommendation). Otherwise the sender's request counts
    // (unless appTimeouts is off):
    // Quickshell passes the D-Bus value through unchanged, in milliseconds
    // (its docs say seconds; a value under 100 can only be seconds, so it's
    // read as such), kept between 2 s and 60 s. "Never expire" (0) is only
    // honoured by notifications with buttons to press (a call, a reminder).
    function timeoutFor(entry) {
        if (entry.critical) return 0;
        const t = entry.alive && Config.notifications.appTimeouts ? entry.notification.expireTimeout : -1;
        if (t === 0 && entry.actions.length > 0) return 0;
        if (!(t > 0)) return Config.notifications.timeout;
        return Math.min(Math.max(t < 100 ? t * 1000 : t, 2000), 60000);
    }

    // One step of popup expiry, `now` in ms. Hovering holds a popup (its
    // timeout restarts on leave); popups waiting for a slot past maxPopups
    // haven't been seen yet, so theirs hasn't started.
    function tick(now) {
        const slots = Math.max(1, Config.notifications.maxPopups);
        popups.forEach((e, i) => {
            if (e.hovered || i >= slots) { e.popupClock = now; return; }
            const t = timeoutFor(e);
            if (t > 0 && now - e.popupClock >= t) hidePopup(e);
        });
    }

    // ── Replacing instead of stacking ──────────────────────────────────────
    function stackTagOf(n) {
        const h = n.hints || {};
        for (const k of ["x-dunst-stack-tag", "x-canonical-private-synchronous", "synchronous", "private-synchronous"]) {
            const v = h[k];
            if (v !== undefined && v !== null && String(v) !== "") return String(v);
        }
        return "";
    }

    // Lower-case text without markup, for comparing with track titles.
    function plain(s) {
        return String(s || "").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&").trim().toLowerCase();
    }

    // Does the notification name the track a player is on? Short titles
    // ("Go", "22") only count as the whole summary.
    function namesTrack(entry) {
        const summary = plain(entry.summary), text = summary + "\n" + plain(entry.body);
        for (const p of Media.players) {
            const title = plain(p.trackTitle);
            if (title.length >= 4 ? text.indexOf(title) >= 0 : title !== "" && summary === title) return true;
        }
        return false;
    }

    function sameContent(a, b) { return a.summary === b.summary && a.body === b.body; }

    function supersedes(newer, older) {
        if (older === newer || older.appName !== newer.appName) return false;
        if (newer.stackTag !== "" && newer.stackTag === older.stackTag) return true;
        if (newer.nowPlaying && older.nowPlaying) return true;
        return sameContent(newer, older);
    }

    // Drop what `entry` replaces from history (and from the popups).
    function supersede(entry) {
        const old = entries.filter(e => supersedes(entry, e));
        if (old.length === 0) return;
        for (const e of old)
            if (!entry.nowPlaying && entry.stackTag === "" && sameContent(entry, e)) entry.repeats += e.repeats;
        entries = entries.filter(e => old.indexOf(e) < 0);
        for (const e of old) retire(e);
    }

    // A player may send its notification before its MPRIS metadata names the
    // new track, so entries from the last 4 s are checked again every half
    // second. Returns whether any are still waiting.
    function recheckNowPlaying() {
        const now = Date.now();
        let waiting = false;
        for (const e of entries.slice()) {
            if (e.nowPlaying || now - e.created > 4000 || entries.indexOf(e) < 0) continue;
            if (namesTrack(e)) {
                e.nowPlaying = true;
                supersede(e);
                if (!wantsPopup(e)) hidePopup(e);
            } else {
                waiting = true;
            }
        }
        return waiting;
    }

    function add(n) {
        n.tracked = true;
        const entry = entryComponent.createObject(null, { notification: n });
        entry.popupChanged.connect(() => root._rev++);
        entry.replaced.connect(() => {
            entry.popup = root.wantsPopup(entry);
            root.entries = [entry].concat(root.entries.filter(e => e !== entry));   // move to top
        });
        entry.withdrawn.connect(() => { if (root.entries.indexOf(entry) >= 0) root.remove(entry); });
        entry.stackTag = stackTagOf(n);
        entry.nowPlaying = namesTrack(entry);
        supersede(entry);
        entry.popup = wantsPopup(entry);
        let list = [entry].concat(entries);

        // Cap history; drop the oldest non-critical entries first.
        const max = Math.max(10, Config.notifications.historyLimit);
        while (list.length > max) {
            const victim = list.slice().reverse().find(e => !e.critical) || list[list.length - 1];
            if (victim.alive) victim.notification.dismiss();
            list = list.filter(e => e !== victim);
            release(victim);
        }
        entries = list;
        if (ShellState.notificationsOpen) _readAt = entry.created;     // seen as it arrives
        if (!entry.nowPlaying && Media.players.length > 0 && !nowPlayingCheck.running) nowPlayingCheck.start();
    }

    Component {
        id: entryComponent
        NotificationEntry {}
    }

    LazyLoader {
        id: loader
        active: root.serverEnabled

        NotificationServer {
            keepOnReload: true
            persistenceSupported: true
            bodySupported: true
            bodyMarkupSupported: true
            bodyHyperlinksSupported: false
            bodyImagesSupported: false
            actionsSupported: true
            imageSupported: true

            onNotification: n => root.add(n)
        }
    }

    Process {
        id: swayncCheck
        command: ["sh", "-c", "pgrep -u \"$(id -u)\" -x swaync >/dev/null"]
        onExited: code => {
            root.swayncRunning = code === 0;
            if (root.serverEnabled && root.swayncRunning)
                console.warn("[mono-slate] notifications enabled but SwayNC holds the name; run: mono-slate-shell use-notifications");
        }
    }

    // Startup check is delayed past login autostart, then re-run on demand.
    Timer {
        interval: 4000
        running: true
        onTriggered: root.checkConflict()
    }
    onServerEnabledChanged: checkConflict()

    // Single ticker drives popup expiry (no timer per notification).
    Timer {
        interval: 250
        repeat: true
        running: root.popups.length > 0
        onTriggered: root.tick(Date.now())
    }

    Timer {
        id: nowPlayingCheck
        interval: 500
        repeat: true
        onTriggered: if (!root.recheckNowPlaying()) stop()
    }

    // Opening the center counts as seeing the popups.
    Connections {
        target: ShellState
        function onNotificationsOpenChanged() {
            if (ShellState.notificationsOpen) root.hideAll();
        }
    }

    // Relative times ("5M") on the cards move on once a minute, only while
    // something shows them.
    readonly property date minute: minuteClock.date
    SystemClock {
        id: minuteClock
        enabled: ShellState.notificationsOpen || root.popups.length > 0
        precision: SystemClock.Minutes
    }
}
