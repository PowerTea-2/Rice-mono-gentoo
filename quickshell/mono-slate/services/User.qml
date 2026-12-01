pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The logged-in user: login name, display name (GECOS from /etc/passwd),
// avatar (~/.face, the freedesktop/AccountsService convention) and a
// time-of-day greeting.
Singleton {
    id: root

    readonly property string login: Quickshell.env("USER") || ""
    property string fullName: ""
    readonly property string displayName: fullName !== "" ? fullName : login
    readonly property string initial: displayName.length > 0 ? displayName[0].toUpperCase() : "?"
    readonly property string facePath: Quickshell.env("HOME") + "/.face"
    // Only set when the file exists, so a missing ~/.face doesn't make the
    // image loader warn on every dashboard open.
    property bool hasAvatar: false
    readonly property string avatar: hasAvatar ? "file://" + facePath : ""

    function refreshAvatar() { faceProbe.reload(); }

    // Re-evaluated by whoever displays it (they hold a clock).
    function greeting(date) {
        const h = date.getHours();
        return h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening";
    }

    // Existence probe only (the image itself is decoded by the UI).
    FileView {
        id: faceProbe
        path: root.facePath
        printErrors: false
        onLoaded: root.hasAvatar = true
        onLoadFailed: root.hasAvatar = false
    }

    FileView {
        path: "/etc/passwd"
        printErrors: false
        onLoaded: {
            const line = text().split("\n").find(l => l.startsWith(root.login + ":"));
            if (!line) return;
            // name:x:uid:gid:GECOS:home:shell — GECOS's first comma field is the full name.
            const gecos = (line.split(":")[4] || "").split(",")[0].trim();
            root.fullName = gecos;
        }
    }
}
