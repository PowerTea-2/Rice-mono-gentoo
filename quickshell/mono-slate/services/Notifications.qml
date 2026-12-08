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
    readonly property int unread: _unread
    property int _unread: 0

    function setDnd(on: bool) { Config.notifications.dnd = on; }
    function toggleDnd() { setDnd(!dnd); }
    function markRead() { _unread = 0; }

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
        _unread = 0;
    }

    function hidePopup(entry) {
        if (!entry || !entry.popup) return;
        entry.popup = false;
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
    }

    // Popup timeout in ms: the sender's request, else the configured default.
    // Critical notifications stay until acted on (spec recommendation).
    function timeoutFor(entry) {
        if (entry.critical) return 0;
        const t = entry.alive ? entry.notification.expireTimeout : -1;
        if (t > 0) return t * 1000;
        if (t === 0) return 0;      // "never expire" requested
        return Config.notifications.timeout;
    }

    function add(n) {
        n.tracked = true;
        const entry = entryComponent.createObject(null, { notification: n });
        entry.popupChanged.connect(() => root._rev++);
        entry.replaced.connect(() => {
            entry.popup = !root.quiet || entry.critical;
            root.entries = [entry].concat(root.entries.filter(e => e !== entry));   // move to top
        });
        entry.withdrawn.connect(() => { if (root.entries.indexOf(entry) >= 0) root.remove(entry); });
        entry.popup = !quiet || entry.critical;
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
        if (!ShellState.notificationsOpen) _unread++;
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
        onTriggered: {
            const now = Date.now();
            for (const e of root.popups) {
                // Hovering holds the popup; its timeout restarts on leave.
                if (e.hovered) { e._time = now; continue; }
                const t = root.timeoutFor(e);
                if (t > 0 && now - e.time >= t) root.hidePopup(e);
            }
        }
    }
}
