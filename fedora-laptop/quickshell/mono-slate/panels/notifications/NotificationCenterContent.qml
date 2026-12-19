import QtQuick
import qs.core
import qs.components
import qs.services

// Notification center: DND + clear, history grouped by app (newest group
// first). Window-agnostic for previewing.
Rectangle {
    id: root

    property real progress: 1
    property real maxHeight: 900

    signal closeRequested()

    // [{ app, items: [entry…] }], groups ordered by their newest item.
    readonly property var groups: {
        const order = [];
        const byApp = {};
        for (const e of Notifications.entries) {
            if (!(e.appName in byApp)) { byApp[e.appName] = []; order.push(e.appName); }
            byApp[e.appName].push(e);
        }
        return order.map(app => ({ app, items: byApp[app] }));
    }

    function focusPanel() {
        Qt.callLater(() => {
            keys.forceActiveFocus();
            groupsIn.target = column;
            groupsIn.play();
        });
    }

    Stagger { id: groupsIn }

    width: Math.max(340, Config.notifications.width + Theme.space.l * 2)
    readonly property real fullHeight: Math.min(maxHeight, header.height + Theme.space.l * 3 + body.contentHeight)
    // Same drop-reveal as the dashboard.
    height: fullHeight * (0.55 + 0.45 * progress)
    radius: Theme.radius
    color: Theme.alpha(Theme.color.surface, Math.min(1, Theme.panelOpacity + 0.08))
    border.width: Theme.hairline
    border.color: Theme.color.border
    clip: true

    opacity: Math.min(1, progress * 1.5)
    transform: Translate { y: (root.progress - 1) * 10 }
    Behavior on height {
        enabled: root.progress >= 1
        NumberAnimation { duration: Motion.expand; easing.type: Easing.OutCubic }
    }

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: root.closeRequested()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_D) { Notifications.toggleDnd(); event.accepted = true; }
            else if (event.key === Qt.Key_Delete) { Notifications.clearAll(); event.accepted = true; }
        }
    }

    // ── Header ─────────────────────────────────────────────────────────────
    Item {
        id: header

        x: Theme.space.l
        y: Theme.space.l
        width: parent.width - Theme.space.l * 2
        height: 40

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Txt {
                text: "NOTIFICATIONS"
                font.pixelSize: Theme.size.small
                font.letterSpacing: 1.6
            }
            Txt {
                text: Notifications.count === 0 ? "NONE" : Notifications.count + " IN HISTORY"
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.2
            }
        }

        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: Theme.space.s

            Chip {
                implicitHeight: 28
                highlighted: Notifications.dnd
                onClicked: Notifications.toggleDnd()
                Glyph { text: Notifications.dnd ? Icons.bellOff : Icons.bell; color: Notifications.dnd ? Theme.color.accent : Theme.color.textSecondary }
                Txt { text: Notifications.dnd ? "DND ON" : "DND"; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2
                      color: Notifications.dnd ? Theme.color.text : Theme.color.textSecondary }
            }

            Chip {
                implicitHeight: 28
                interactive: Notifications.count > 0
                opacity: interactive ? 1 : 0.4
                onClicked: Notifications.clearAll()
                Txt { text: "CLEAR ALL"; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2; color: Theme.color.textSecondary }
            }
        }
    }

    Rectangle {
        anchors.top: header.bottom
        anchors.topMargin: Theme.space.s
        x: Theme.space.l
        width: parent.width - Theme.space.l * 2
        height: Theme.hairline
        color: Theme.color.border
    }

    // ── History ────────────────────────────────────────────────────────────
    Flickable {
        id: body

        anchors { top: header.bottom; topMargin: Theme.space.l; bottom: parent.bottom; bottomMargin: Theme.space.l }
        x: Theme.space.l
        width: parent.width - Theme.space.l * 2
        contentWidth: width
        contentHeight: Math.max(column.implicitHeight, 80)
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Txt {
            anchors.centerIn: parent
            visible: Notifications.count === 0
            text: Notifications.serverActive ? "ALL CLEAR"
                : Notifications.serverEnabled ? "SWAYNC STILL RUNNING · mono-slate-shell use-notifications"
                : "SWAYNC IS HANDLING NOTIFICATIONS"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.5
        }

        Column {
            id: column
            width: parent.width
            spacing: Theme.space.l

            Repeater {
                model: root.groups

                Column {
                    id: group
                    required property var modelData
                    width: column.width
                    spacing: Theme.space.s

                    Item {
                        width: parent.width
                        height: 14
                        Txt {
                            text: group.modelData.app.toUpperCase()
                                  + (group.modelData.items.length > 1 ? "  ·  " + group.modelData.items.length : "")
                            color: Theme.color.textMuted
                            font.pixelSize: Theme.size.tiny
                            font.letterSpacing: 1.4
                        }
                        Txt {
                            anchors.right: parent.right
                            visible: group.modelData.items.length > 1
                            text: "CLEAR"
                            color: clearGroup.containsMouse ? Theme.color.text : Theme.color.textMuted
                            font.pixelSize: Theme.size.tiny
                            font.letterSpacing: 1.2
                            MouseArea {
                                id: clearGroup
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { for (const e of group.modelData.items) Notifications.dismiss(e); }
                            }
                        }
                    }

                    Repeater {
                        model: group.modelData.items
                        NotificationCard {
                            required property var modelData
                            width: group.width
                            entry: modelData
                            showApp: false
                            onDismissRequested: Notifications.dismiss(modelData)
                        }
                    }
                }
            }
        }
    }
}
