import QtQuick
import qs.core
import qs.components
import qs.services

// OSD card content; hosted by Osd.qml, previewable offscreen.
Rectangle {
    id: card

    // "volume" | "mic" | "media" | "caps" | "brightness" | "kbd" | "battery" | "profile"
    property string kind: "volume"
    property real progress: 1

    width: 300
    height: 60
    radius: Theme.radius
    color: Theme.alpha(Theme.color.surface, Math.min(1, Theme.panelOpacity + 0.08))
    border.width: Theme.hairline
    border.color: Theme.color.border
    opacity: card.progress
    transform: Translate { y: (1 - card.progress) * 10 }
    scale: 0.94 + 0.06 * card.progress

    // ── Levels: volume, microphone, screen and keyboard backlight ──────
    Item {
        id: levels
        anchors.fill: parent
        anchors.margins: Theme.space.l
        visible: k === "volume" || k === "mic" || k === "brightness" || k === "kbd"

        readonly property string k: card.kind
        readonly property bool muted: k === "mic" ? Audio.sourceMuted : k === "volume" ? Audio.muted : false
        readonly property real level: k === "mic" ? Audio.sourceVolume
                                    : k === "brightness" ? Brightness.level
                                    : k === "kbd" ? Brightness.kbdLevel
                                    : Audio.volume
        // Keyboard backlights have a few fixed steps: one segment each.
        readonly property bool stepped: k === "kbd"
        readonly property string label: muted ? "MUTE"
            : stepped ? (Brightness.kbdRaw === 0 ? "OFF" : Brightness.kbdRaw + "/" + Brightness.kbdMax)
            : Math.round(level * 100).toString()

        Glyph {
            id: glyph
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: 22
            text: levels.k === "mic" ? Icons.micState(levels.muted)
                : levels.k === "brightness" ? Icons.brightness(levels.level)
                : levels.k === "kbd" ? Icons.keyboardLight
                : Icons.volume(levels.level, levels.muted)
            color: levels.muted ? Theme.color.accent : Theme.color.text
            font.pixelSize: Theme.size.title
        }

        UsageBar {
            anchors { left: glyph.right; leftMargin: Theme.space.l; right: value.left; rightMargin: Theme.space.l; verticalCenter: parent.verticalCenter }
            segments: levels.stepped ? Math.max(1, Brightness.kbdMax) : 20
            height: 10
            alertAt: 2              // never accent for a level
            value: levels.muted ? 0 : levels.level
            // Glide between levels instead of jumping a step per key press.
            Behavior on value { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
        }

        Txt {
            id: value
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 44
            horizontalAlignment: Text.AlignRight
            readonly property bool word: levels.muted || levels.label === "OFF"
            role: word ? "mono" : "display"
            text: levels.label
            color: levels.muted ? Theme.color.accent : word ? Theme.color.textSecondary : Theme.color.text
            font.pixelSize: word ? Theme.size.small : Theme.size.title + 4
            font.weight: Font.Bold
        }
    }

    // ── Battery: plugged / unplugged / low / critical ──────────────────
    Item {
        id: battery
        anchors.fill: parent
        anchors.leftMargin: Theme.space.l
        anchors.rightMargin: Theme.space.l
        visible: card.kind === "battery"

        readonly property string event: Battery.event
        readonly property bool alarm: event === "critical" || (event === "low" && !Battery.plugged)
        readonly property color ink: event === "critical" ? Theme.color.accent
                                   : event === "low" ? Theme.color.warning : Theme.color.text

        Glyph {
            id: batteryGlyph
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: 22
            text: battery.event === "plug" ? Icons.plug
                : battery.event === "unplug" ? Icons.unplug
                : Icons.battery(Battery.fraction, Battery.charging)
            color: battery.ink
            font.pixelSize: Theme.size.title
            // A slow pulse while the warning is up.
            SequentialAnimation on opacity {
                running: battery.visible && battery.alarm && Motion.enabled
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 0.35; duration: Motion.d(600); easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: Motion.d(600); easing.type: Easing.InOutSine }
            }
        }

        Column {
            anchors { left: batteryGlyph.right; leftMargin: Theme.space.l; right: batteryValue.left; rightMargin: Theme.space.m; verticalCenter: parent.verticalCenter }
            spacing: 1
            Txt {
                width: parent.width
                elide: Text.ElideRight
                text: battery.event === "plug" ? (Battery.charging ? "CHARGING" : Battery.full ? "PLUGGED IN · FULL" : "PLUGGED IN")
                    : battery.event === "unplug" ? "ON BATTERY"
                    : battery.event === "critical" ? "BATTERY CRITICAL"
                    : "BATTERY LOW"
                color: battery.event === "critical" ? Theme.color.accent : Theme.color.text
                font.pixelSize: Theme.size.small
                font.letterSpacing: 1.4
            }
            Txt {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideRight
                text: battery.event === "critical" || battery.event === "low"
                      ? (Battery.timeLabel !== "" ? Battery.timeLabel.toUpperCase() + " · PLUG IN" : "PLUG IN")
                      : Battery.timeLabel.toUpperCase()
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.2
            }
        }

        Txt {
            id: batteryValue
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            role: "display"
            text: Battery.percent + "%"
            color: battery.ink
            font.pixelSize: Theme.size.title + 4
            font.weight: Font.Bold
        }
    }

    // ── Power profile ──────────────────────────────────────────────────
    Row {
        anchors.centerIn: parent
        spacing: Theme.space.l
        visible: card.kind === "profile"

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            text: Icons.profile(Profiles.current)
            color: Profiles.performance ? Theme.color.accent : Theme.color.text
            font.pixelSize: Theme.size.title + 2
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            text: Profiles.label(Profiles.current)
            font.pixelSize: Theme.size.small
            font.letterSpacing: 1.6
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            visible: Profiles.degraded !== "" && Profiles.performance
            text: "· " + Profiles.degraded
            color: Theme.color.warning
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.2
        }
    }

    // ── Caps Lock ──────────────────────────────────────────────────────────
    Row {
        anchors.centerIn: parent
        spacing: Theme.space.l
        visible: card.kind === "caps"

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            text: Icons.capsLock
            color: Keyboard.capsLock ? Theme.color.warning : Theme.color.textMuted
            font.pixelSize: Theme.size.title + 4
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            text: Keyboard.capsLock ? "CAPS LOCK ON" : "CAPS LOCK OFF"
            color: Keyboard.capsLock ? Theme.color.text : Theme.color.textSecondary
            font.pixelSize: Theme.size.small
            font.letterSpacing: 1.6
        }
    }

    // ── Track change ───────────────────────────────────────────────────
    Row {
        anchors.fill: parent
        anchors.margins: Theme.space.m
        spacing: Theme.space.l
        visible: card.kind === "media"

        Rectangle {
            width: 44; height: 44
            radius: Theme.radiusSmall
            color: Theme.color.subtle
            clip: true
            Image {
                anchors.fill: parent
                source: Media.player ? Media.player.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(88, 88)
                asynchronous: true
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 44 - parent.spacing
            spacing: 1
            Txt {
                width: parent.width
                text: (Media.playing ? "▶ " : "‖ ") + (Media.player ? Media.player.identity.toUpperCase() : "")
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.2
            }
            Txt { width: parent.width; role: "sans"; text: Media.title(Media.player); font.pixelSize: Theme.size.label; font.weight: Font.Medium }
            Txt { width: parent.width; role: "sans"; text: Media.artist(Media.player); color: Theme.color.textSecondary; font.pixelSize: Theme.size.small; visible: text !== "" }
        }
    }
}
