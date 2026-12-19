import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Now-playing card. `compact` for the overview, full size for the Media
// section (adds album, seekable progress and the player switcher).
Rectangle {
    id: root

    property bool compact: true
    readonly property var player: Media.player
    readonly property int art: compact ? 56 : 112

    implicitHeight: Media.available ? content.implicitHeight + Theme.space.l * 2 : emptyRow.implicitHeight + Theme.space.l * 2
    radius: Theme.radiusSmall
    color: Theme.color.elevated
    border.width: Theme.hairline
    border.color: Theme.alpha(Theme.color.border, 0.6)

    // Nothing playing: Dot sleeps.
    Row {
        id: emptyRow
        anchors.centerIn: parent
        visible: !Media.available
        spacing: Theme.space.l

        Mascot {
            anchors.verticalCenter: parent.verticalCenter
            visible: Config.visualiser.mascot && parent.visible
            dot: 3
        }

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            text: "NOTHING PLAYING"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.4
        }
    }

    Column {
        id: content

        visible: Media.available
        x: Theme.space.l
        y: Theme.space.l
        width: parent.width - Theme.space.l * 2
        spacing: Theme.space.m

        Row {
            width: parent.width
            spacing: Theme.space.l

            // Album art, or a dot-matrix placeholder.
            Rectangle {
                width: root.art
                height: root.art
                radius: Theme.radiusSmall
                color: Theme.color.subtle
                clip: true

                Grid {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    columns: 5
                    spacing: 3
                    Repeater {
                        model: 25
                        Rectangle {
                            required property int index
                            width: 3; height: 3; radius: 0.5
                            color: index === 12 ? Theme.color.accent : Theme.color.borderStrong
                        }
                    }
                }

                Image {
                    id: art
                    anchors.fill: parent
                    source: root.player ? root.player.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(root.art * 2, root.art * 2)
                    asynchronous: true
                    cache: true
                }
            }

            Column {
                width: parent.width - root.art - Theme.space.l - (topDot.visible ? topDot.width + Theme.space.l : 0)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Txt {
                    width: parent.width
                    visible: !root.compact
                    text: root.player ? root.player.identity.toUpperCase() : ""
                    color: Theme.color.textMuted
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.4
                }
                Txt {
                    width: parent.width
                    role: "sans"
                    text: Media.title(root.player)
                    font.pixelSize: root.compact ? Theme.size.label : Theme.size.title
                    font.weight: Font.Medium
                }
                Txt {
                    width: parent.width
                    role: "sans"
                    visible: text !== ""
                    text: Media.artist(root.player)
                    color: Theme.color.textSecondary
                    font.pixelSize: Theme.size.body
                }
                Txt {
                    width: parent.width
                    role: "sans"
                    visible: !root.compact && text !== ""
                    text: root.player ? root.player.trackAlbum : ""
                    color: Theme.color.textMuted
                    font.pixelSize: Theme.size.small
                }

                // Compact: controls sit beside the text.
                Controls { visible: root.compact; topPadding: Theme.space.s }
            }

            // Compact: Dot shares the top row.
            Mascot {
                id: topDot
                anchors.verticalCenter: parent.verticalCenter
                visible: root.compact && Config.visualiser.mascot
                dot: 3
            }
        }

        // Spectrum + Dot, when playing.
        Row {
            visible: Config.visualiser.enabled && Media.available
            width: parent.width
            spacing: Theme.space.l

            VisualiserBars {
                anchors.bottom: parent.bottom
                width: parent.width - (dot.visible ? dot.width + parent.spacing : 0)
                rows: root.compact ? 4 : 8
                dot: root.compact ? 2.5 : 3
            }

            Mascot {
                id: dot
                visible: !root.compact && Config.visualiser.mascot
                dot: 4
            }
        }

        // Full: progress + controls + players.
        Column {
            visible: !root.compact
            width: parent.width
            spacing: Theme.space.s

            Slider {
                width: parent.width
                interactive: root.player !== null && root.player.canSeek && root.player.positionSupported
                value: root.player && root.player.length > 0 ? root.player.position / root.player.length : 0
                step: 0.02
                onMoved: v => { if (root.player) root.player.position = v * root.player.length; }
            }

            Item {
                width: parent.width
                height: 14
                Txt {
                    text: Media.formatTime(root.player ? root.player.position : 0)
                    color: Theme.color.textSecondary
                    font.pixelSize: Theme.size.tiny
                }
                Txt {
                    anchors.right: parent.right
                    text: root.player && root.player.lengthSupported ? Media.formatTime(root.player.length) : "--:--"
                    color: Theme.color.textSecondary
                    font.pixelSize: Theme.size.tiny
                }
            }

            Controls { anchors.horizontalCenter: parent.horizontalCenter; large: true }

            // Player switcher, only when there is a choice.
            Row {
                visible: Media.players.length > 1
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.space.s
                topPadding: Theme.space.s

                Repeater {
                    model: Media.players
                    Chip {
                        id: playerChip
                        required property var modelData
                        implicitHeight: 24
                        highlighted: modelData === root.player
                        onClicked: Media.choose(modelData)
                        Txt {
                            text: (playerChip.modelData.identity || "Player").toUpperCase()
                            color: playerChip.highlighted ? Theme.color.text : Theme.color.textMuted
                            font.pixelSize: Theme.size.tiny
                            font.letterSpacing: 1.2
                        }
                    }
                }
            }
        }
    }

    component Controls: Row {
        id: ctl
        property bool large: false
        spacing: large ? Theme.space.l : Theme.space.xs

        Chip {
            interactive: Media.player !== null && Media.player.canGoPrevious
            opacity: interactive ? 1 : 0.35
            onClicked: Media.player.previous()
            Glyph { text: Icons.previous; font.pixelSize: ctl.large ? Theme.size.title : Theme.size.body }
        }
        Chip {
            interactive: Media.player !== null && Media.player.canTogglePlaying
            highlighted: Media.playing
            onClicked: Media.player.togglePlaying()
            Glyph {
                text: Media.playing ? Icons.pause : Icons.play
                font.pixelSize: ctl.large ? Theme.size.title + 4 : Theme.size.body
            }
        }
        Chip {
            interactive: Media.player !== null && Media.player.canGoNext
            opacity: interactive ? 1 : 0.35
            onClicked: Media.player.next()
            Glyph { text: Icons.next; font.pixelSize: ctl.large ? Theme.size.title : Theme.size.body }
        }
    }
}
