import QtQuick
import Quickshell.Hyprland
import qs.core
import qs.components

// Class + title of the active window, shown only on the monitor it lives on.
Item {
    id: root

    required property HyprlandMonitor monitor
    property int maxWidth: 420

    readonly property var toplevel: Hyprland.activeToplevel
    readonly property bool onThisMonitor: toplevel !== null && toplevel.monitor === monitor
    // Reverse-DNS app ids read better as their last part
    // (com.mitchellh.ghostty → GHOSTTY, org.gnome.Nautilus → NAUTILUS).
    readonly property string rawClass: onThisMonitor && toplevel.lastIpcObject ? (toplevel.lastIpcObject.class ?? "") : ""
    readonly property string appClass: /^[\w-]+(\.[\w-]+)+$/.test(rawClass) ? rawClass.slice(rawClass.lastIndexOf(".") + 1) : rawClass
    readonly property string title: onThisMonitor ? toplevel.title : ""

    // Widths are derived from implicit sizes only (no binding through the
    // laid-out width) so elision never feeds back into layout.
    readonly property bool hasClass: appClass !== ""
    readonly property real classWidth: hasClass ? Math.min(Math.ceil(clsMetrics.advanceWidth), 160) : 0
    readonly property real gap: hasClass ? Theme.space.m : 0
    readonly property real titleWidth: Math.max(0, Math.min(ttl.implicitWidth, maxWidth - classWidth - gap))

    implicitHeight: Theme.barHeight

    // Crossfade-in when focus moves to another window (not on every title
    // update: terminals and browsers retitle constantly).
    onToplevelChanged: if (Motion.enabled && toplevel !== null) swap.restart()
    SequentialAnimation {
        id: swap
        PropertyAction { target: root; property: "opacity"; value: 0.25 }
        NumberAnimation { target: root; property: "opacity"; to: 1; duration: Motion.small; easing.type: Easing.OutCubic }
    }
    implicitWidth: classWidth + gap + titleWidth

    Txt {
        id: cls

        anchors.verticalCenter: parent.verticalCenter
        width: root.classWidth
        text: root.appClass.toUpperCase()
        color: Theme.color.textMuted
        font.pixelSize: Theme.size.tiny
        font.letterSpacing: 1.2
        visible: root.hasClass

        // Measured separately: a hidden, zero-width Text may not re-layout,
        // leaving implicitWidth stale.
        TextMetrics {
            id: clsMetrics
            font: cls.font
            text: cls.text
        }
    }

    Txt {
        id: ttl

        anchors.verticalCenter: parent.verticalCenter
        x: root.classWidth + root.gap
        width: root.titleWidth
        role: "sans"
        text: root.title
        color: Theme.color.textSecondary
    }
}
