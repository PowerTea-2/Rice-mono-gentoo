import QtQuick
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// One notification: icon · app · time · summary · body · actions.
// Used by both popups and the notification center.
Rectangle {
    id: root

    required property var entry
    // Placeholder used if the entry is gone before this delegate is.
    readonly property var e: entry ?? ({ appName: "", summary: "", body: "", iconSource: "", time: 0, repeats: 1,
                                         critical: false, actions: [], defaultAction: null, hovered: false })
    property bool showApp: true
    property bool elevated: false       // popups float; center cards sit flat

    // X button or middle-click: remove the notification. Body click: the
    // default action, or without one just get it out of the way (popups
    // hide, center ignores). Right-click: out of the way, no action.
    // Popups: a hairline along the bottom that drains over the timeout.
    // Holds while hovered; restarts when the sender replaces the content.
    property bool countdown: false
    readonly property int timeout: countdown && root.entry ? Notifications.timeoutFor(root.entry) : 0
    property real remaining: 1

    NumberAnimation on remaining {
        id: drain
        running: false
        from: 1; to: 0
        duration: Math.max(1, root.timeout)
    }

    function restartDrain() {
        if (timeout > 0) { remaining = 1; drain.restart(); }
    }

    Component.onCompleted: restartDrain()
    // A card can go away under the pointer (dismissed, replaced) without a
    // leave event; don't leave its entry held.
    Component.onDestruction: if (root.entry && root.countdown && area.containsMouse) root.entry.hovered = false
    onTimeoutChanged: restartDrain()
    Connections {
        target: root.entry
        ignoreUnknownSignals: true
        function onPopupClockChanged() { if (!root.e.hovered) root.restartDrain(); }
        function onHoveredChanged() {
            if (root.e.hovered) { drain.stop(); root.remaining = 1; }
            else root.restartDrain();
        }
    }

    Rectangle {
        visible: root.countdown && root.timeout > 0
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: Theme.space.l; bottomMargin: 1 }
        width: (parent.width - Theme.space.l * 2) * root.remaining
        height: 1
        color: Theme.color.borderStrong
        z: 1
    }

    signal dismissRequested()
    signal hideRequested()

    implicitHeight: content.implicitHeight + Theme.space.l * 2
    radius: Theme.radiusSmall
    color: elevated ? Theme.alpha(Theme.color.surface, Math.min(1, Theme.panelOpacity + 0.08)) : Theme.color.elevated
    border.width: Theme.hairline
    border.color: entry.critical ? Theme.alpha(Theme.color.accent, 0.6)
                : elevated ? Theme.color.border : Theme.alpha(Theme.color.border, 0.6)

    // Critical: a short accent bar on the left edge, nothing louder.
    Rectangle {
        visible: root.e.critical
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: Theme.space.m }
        width: 2
        color: Theme.color.accent
    }

    function relTime(t) {
        const s = Math.floor((Date.now() - t) / 1000);
        if (s < 45) return "NOW";
        if (s < 3600) return Math.round(s / 60) + "M";
        if (s < 86400) return Math.round(s / 3600) + "H";
        return Qt.formatDateTime(new Date(t), "dd MMM").toUpperCase();
    }

    function click(button) {
        if (!root.entry) return;
        if (button === Qt.MiddleButton) root.dismissRequested();
        else if (button === Qt.RightButton || !root.e.defaultAction) root.hideRequested();
        else Notifications.invoke(root.entry, root.e.defaultAction);
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: root.e.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
        // Only popups hold their timeout while pointed at.
        onContainsMouseChanged: if (root.entry && root.countdown) root.entry.hovered = containsMouse
        onClicked: mouse => root.click(mouse.button)
    }

    Column {
        id: content

        // Critical cards make room for the accent bar.
        x: Theme.space.l + (root.e.critical ? Theme.space.s : 0)
        y: Theme.space.l
        width: parent.width - Theme.space.l * 2 - (root.e.critical ? Theme.space.s : 0)
        spacing: Theme.space.s

        // ── Header: app (popups; the center groups by app), time, repeats ──
        Item {
            width: parent.width
            height: 16

            Txt {
                id: app
                visible: root.showApp
                anchors.verticalCenter: parent.verticalCenter
                text: root.e.appName.toUpperCase()
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.4
                width: visible ? Math.min(implicitWidth, parent.width - 110) : 0
            }

            Txt {
                anchors { left: app.right; leftMargin: app.visible ? Theme.space.m : 0; verticalCenter: parent.verticalCenter }
                // "×3": identical notifications folded into this one.
                text: { Notifications.minute; return root.relTime(root.e.time) + (root.e.repeats > 1 ? "  ×" + root.e.repeats : ""); }
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
            }
        }

        Row {
            width: parent.width
            spacing: Theme.space.l

            IconImage {
                id: icon
                visible: root.e.iconSource !== "" && status !== Image.Error
                implicitSize: 36
                source: root.e.iconSource
            }

            Column {
                width: parent.width - (icon.visible ? icon.width + parent.spacing : 0)
                spacing: 2

                Txt {
                    width: parent.width
                    role: "sans"
                    text: root.e.summary
                    font.pixelSize: Theme.size.label
                    font.weight: Font.Medium
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                }

                Txt {
                    width: parent.width
                    visible: text !== ""
                    role: "sans"
                    // StyledText: the safe HTML subset (b, i, u, a, br, img off).
                    textFormat: Text.StyledText
                    text: root.e.body
                    color: Theme.color.textSecondary
                    font.pixelSize: Theme.size.body
                    wrapMode: Text.Wrap
                    maximumLineCount: root.elevated ? 4 : 8
                    elide: Text.ElideRight
                }
            }
        }

        // ── Actions ────────────────────────────────────────────────────────
        Row {
            visible: root.e.actions.length > 0
            width: parent.width
            spacing: Theme.space.s

            Repeater {
                model: root.e.actions

                Rectangle {
                    id: btn
                    required property var modelData
                    width: (parent.width - parent.spacing * (root.e.actions.length - 1)) / root.e.actions.length
                    height: 28
                    radius: Theme.radiusSmall
                    color: btnArea.containsMouse ? Theme.color.borderStrong : Theme.color.subtle

                    Txt {
                        anchors.centerIn: parent
                        width: parent.width - Theme.space.m * 2
                        horizontalAlignment: Text.AlignHCenter
                        role: "sans"
                        text: btn.modelData.text
                        font.pixelSize: Theme.size.small
                    }

                    MouseArea {
                        id: btnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifications.invoke(root.entry, btn.modelData)
                    }
                }
            }
        }
    }

    // Close (dismiss) button, shown on hover.
    Rectangle {
        anchors { top: parent.top; right: parent.right; margins: Theme.space.s }
        width: 22; height: 22
        radius: Theme.radiusSmall
        visible: area.containsMouse || closeArea.containsMouse
        color: closeArea.containsMouse ? Theme.color.subtle : "transparent"

        Glyph {
            anchors.centerIn: parent
            text: Icons.close
            font.pixelSize: Theme.size.small
            color: Theme.color.textSecondary
        }

        MouseArea {
            id: closeArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dismissRequested()
        }
    }
}
