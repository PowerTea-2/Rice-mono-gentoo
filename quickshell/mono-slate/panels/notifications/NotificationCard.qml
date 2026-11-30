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
    property bool showApp: true
    property bool elevated: false       // popups float; center cards sit flat

    // X button: remove the notification. Body click without a default
    // action: just get it out of the way (popups hide, center ignores).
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
        visible: root.entry.critical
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

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.entry.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
        onContainsMouseChanged: root.entry.hovered = containsMouse
        onClicked: {
            if (root.entry.defaultAction) Notifications.invoke(root.entry, root.entry.defaultAction);
            else root.hideRequested();
        }
    }

    Column {
        id: content

        // Critical cards make room for the accent bar.
        x: Theme.space.l + (root.entry.critical ? Theme.space.s : 0)
        y: Theme.space.l
        width: parent.width - Theme.space.l * 2 - (root.entry.critical ? Theme.space.s : 0)
        spacing: Theme.space.s

        // ── Header: icon, app, time, close ─────────────────────────────────
        Item {
            width: parent.width
            height: 16
            visible: root.showApp

            Txt {
                id: app
                anchors.verticalCenter: parent.verticalCenter
                text: root.entry.appName.toUpperCase()
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.4
                width: Math.min(implicitWidth, parent.width - 80)
            }

            Txt {
                anchors { left: app.right; leftMargin: Theme.space.m; verticalCenter: parent.verticalCenter }
                text: root.relTime(root.entry.time)
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
            }
        }

        Row {
            width: parent.width
            spacing: Theme.space.l

            IconImage {
                id: icon
                visible: root.entry.iconSource !== "" && status !== Image.Error
                implicitSize: 36
                source: root.entry.iconSource
            }

            Column {
                width: parent.width - (icon.visible ? icon.width + parent.spacing : 0)
                spacing: 2

                Txt {
                    width: parent.width
                    role: "sans"
                    text: root.entry.summary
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
                    text: root.entry.body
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
            visible: root.entry.actions.length > 0
            width: parent.width
            spacing: Theme.space.s

            Repeater {
                model: root.entry.actions

                Rectangle {
                    id: btn
                    required property var modelData
                    width: (parent.width - parent.spacing * (root.entry.actions.length - 1)) / root.entry.actions.length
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
            text: ""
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
