import QtQuick

// Mock of Quickshell.Wayland IdleMonitor (ext-idle-notify-v1). Previews set
// isIdle directly.
QtObject {
    property bool enabled: true
    property real timeout: 0
    property bool respectInhibitors: true
    property bool isIdle: false
}
