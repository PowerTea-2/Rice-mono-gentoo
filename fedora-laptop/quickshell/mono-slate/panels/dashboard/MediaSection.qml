import QtQuick
import qs.core
import qs.components
import qs.services

// Full now-playing view, plus recent screen recordings.
Column {
    id: root

    spacing: Theme.space.m

    // Path of the recording armed for deletion (second click deletes).
    property string armed: ""
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = "" }

    MediaCard {
        width: parent.width
        compact: false
    }

    Card {
        width: parent.width
        title: "RECORDINGS"
        trailing: Recording.active ? "● REC " + Recording.format(Recording.elapsed) : ""

        Txt {
            visible: Recordings.items.length === 0
            text: "None yet. Caps Lock records the screen."
            color: Theme.color.textSecondary
            font.pixelSize: Theme.size.small
        }

        Repeater {
            model: Recordings.items

            Item {
                id: rec
                required property var modelData
                readonly property bool isArmed: root.armed === modelData.path
                width: parent.width
                height: 34

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusSmall
                    color: openArea.containsMouse ? Theme.color.subtle : "transparent"
                }

                Glyph {
                    id: icon
                    anchors { left: parent.left; leftMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
                    text: Icons.film
                    color: Theme.color.textSecondary
                }

                Column {
                    anchors { left: icon.right; leftMargin: Theme.space.m; right: del.left; rightMargin: Theme.space.m
                              verticalCenter: parent.verticalCenter }
                    Txt {
                        width: parent.width
                        text: Qt.formatDateTime(new Date(rec.modelData.time), "ddd d MMM  ·  HH:mm")
                        font.pixelSize: Theme.size.small
                    }
                    Txt {
                        width: parent.width
                        text: Recordings.formatSize(rec.modelData.size) + "  ·  " + rec.modelData.name
                        elide: Text.ElideMiddle
                        color: Theme.color.textMuted
                        font.pixelSize: Theme.size.tiny
                    }
                }

                MouseArea {
                    id: openArea
                    anchors { left: parent.left; right: del.left; top: parent.top; bottom: parent.bottom }
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Recordings.open(rec.modelData); ShellState.closeOverlay(); }
                }

                // Delete: first click arms (turns red), second within 3 s deletes.
                Chip {
                    id: del
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    implicitHeight: 26
                    highlighted: rec.isArmed
                    onClicked: {
                        if (rec.isArmed) { root.armed = ""; Recordings.remove(rec.modelData); }
                        else { root.armed = rec.modelData.path; disarm.restart(); }
                    }
                    Glyph { text: Icons.trash; color: rec.isArmed ? Theme.color.accent : Theme.color.textMuted }
                    Txt { visible: rec.isArmed; text: "DELETE"; color: Theme.color.accent; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2 }
                }
            }
        }

        Chip {
            anchors.right: parent.right
            implicitHeight: 26
            onClicked: { Recordings.openFolder(); ShellState.closeOverlay(); }
            Glyph { text: Icons.folder; color: Theme.color.textSecondary }
            Txt { text: "OPEN FOLDER ↗"; color: Theme.color.textSecondary; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2 }
        }
    }
}
