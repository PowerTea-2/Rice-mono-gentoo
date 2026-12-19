import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Session menu body: clock header, action tiles, key hints.
// Destructive actions arm on first press and run on the second (3 s window).
Item {
    id: root

    property real progress: 1
    property int current: 0
    property string armed: ""            // action id awaiting confirmation

    signal closeRequested()

    function reset() {
        Qt.callLater(() => { cascade.target = tiles; cascade.play(); });
        current = Math.max(0, Session.actions.findIndex(a => a.id === ShellState.sessionFocus));
        ShellState.sessionFocus = "";
        armed = "";
        Qt.callLater(() => keys.forceActiveFocus());
    }

    function trigger(index) {
        const a = Session.actions[index];
        if (!a) return;
        current = index;
        if (a.confirm && armed !== a.id) {
            armed = a.id;
            disarm.restart();
            return;
        }
        armed = "";
        root.closeRequested();
        // Let the overlay start closing before the session changes.
        Qt.callLater(() => Session.run(a.id));
    }

    implicitWidth: tiles.width
    implicitHeight: column.height
    opacity: Math.min(1, progress * 1.4)
    scale: 0.96 + 0.04 * progress

    Stagger { id: cascade; rise: 18 }

    Timer { id: disarm; interval: 3000; onTriggered: root.armed = "" }

    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            const k = event.key;
            const n = Session.actions.length;
            if (k === Qt.Key_Escape || k === Qt.Key_C) root.closeRequested();
            else if (k === Qt.Key_Left || k === Qt.Key_Backtab) { root.current = (root.current - 1 + n) % n; root.armed = ""; }
            else if (k === Qt.Key_Right || k === Qt.Key_Tab) { root.current = (root.current + 1) % n; root.armed = ""; }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.trigger(root.current);
            else {
                const letter = event.text.toUpperCase();
                const i = Session.actions.findIndex(a => a.key === letter);
                if (i < 0) return;
                root.trigger(i);
            }
            event.accepted = true;
        }
    }

    Column {
        id: column
        spacing: Theme.space.xxl

        // ── Header ─────────────────────────────────────────────────────────
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.space.s

            SystemClock { id: clock; precision: SystemClock.Minutes }

            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                role: "display"
                text: Qt.formatDateTime(clock.date, "HH:mm")
                font.pixelSize: Theme.size.hero + 16
                font.weight: Font.Bold
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: (SystemInfo.hostname + "  ·  UP " + SystemInfo.formatUptime(SystemInfo.uptime)).toUpperCase()
                color: Theme.color.textSecondary
                font.pixelSize: Theme.size.small
                font.letterSpacing: 1.6
            }
        }

        // ── Tiles ──────────────────────────────────────────────────────────
        Row {
            id: tiles
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.space.l

            Repeater {
                model: Session.actions

                Rectangle {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool selected: root.current === index
                    readonly property bool isArmed: root.armed === modelData.id

                    width: 124
                    height: 124
                    radius: Theme.radius
                    color: isArmed ? Theme.color.accent
                         : selected ? Theme.color.text
                         : area.containsMouse ? Theme.color.subtle : Theme.color.elevated
                    border.width: Theme.hairline
                    border.color: selected || isArmed ? "transparent" : Theme.color.border

                    // White on the red confirm state reads better than dark ink.
                    readonly property color ink: selected && !isArmed ? Theme.color.background : Theme.color.text

                    Behavior on color { ColorAnimation { duration: Motion.hover; easing.type: Easing.OutCubic } }

                    Txt {
                        anchors { top: parent.top; right: parent.right; margins: Theme.space.m }
                        text: tile.modelData.key
                        color: tile.isArmed ? Theme.alpha(Theme.color.text, 0.7)
                             : tile.selected ? Theme.alpha(Theme.color.background, 0.55) : Theme.color.textMuted
                        font.pixelSize: Theme.size.tiny
                        font.letterSpacing: 1.0
                    }

                    Glyph {
                        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 32 }
                        text: tile.modelData.glyph
                        color: tile.ink
                        font.pixelSize: 28
                    }

                    Txt {
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 20 }
                        role: tile.isArmed ? "mono" : "sans"
                        text: tile.isArmed ? "CONFIRM" : tile.modelData.label
                        color: tile.ink
                        font.pixelSize: tile.isArmed ? Theme.size.small : Theme.size.label
                        font.weight: Font.Medium
                        font.letterSpacing: tile.isArmed ? 1.6 : 0
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: if (root.current !== tile.index) { root.current = tile.index; root.armed = ""; }
                        onClicked: root.trigger(tile.index)
                    }
                }
            }
        }

        // ── Hints ──────────────────────────────────────────────────────────
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.armed !== ""
                  ? "PRESS AGAIN TO " + Session.actions.find(a => a.id === root.armed).label.toUpperCase()
                  : "← →  SELECT    ↵  RUN    L E U R S  SHORTCUTS    ESC  CANCEL"
            color: root.armed !== "" ? Theme.color.text : Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.4
        }
    }
}
