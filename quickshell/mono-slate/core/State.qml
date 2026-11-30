pragma Singleton

import QtQuick
import Quickshell

// Shared, shell-wide UI state. Panels added in later phases register here so
// only one overlay is open at a time.
Singleton {
    id: root

    // Name of the open overlay ("" when none). Later phases: "launcher",
    // "dashboard", "session", "settings".
    property string overlay: ""

    function toggleOverlay(name: string) {
        overlay = overlay === name ? "" : name;
    }

    function closeOverlay() { overlay = ""; }
}
