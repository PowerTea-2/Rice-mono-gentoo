import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Right-hand status group: caffeine · network · audio · battery · notifications.
// Glyphs are Font Awesome codepoints from Symbols Nerd Font Mono.
Row {
    id: root

    spacing: 0

    property bool showRecording: true

    // ── Recording (while mono-slate-record runs; click stops it) ───────────
    Chip {
        visible: Recording.active && root.showRecording
        highlighted: true
        onClicked: Recording.toggle()

        Rectangle {
            id: recDot
            anchors.verticalCenter: parent.verticalCenter
            width: 8; height: 8; radius: 4
            color: Theme.color.accent
            // REC blink on the seconds tick: one repaint a second instead
            // of a continuous animation for the whole recording.
            opacity: Recording.elapsed % 2 === 0 ? 1 : 0.3
            Behavior on opacity { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
        }
        Txt {
            text: Recording.format(Recording.elapsed)
            font.pixelSize: Theme.size.small
            color: Theme.color.text
        }
    }

    // ── Caps Lock ──────────────────────────────────────────────────────────
    Chip {
        visible: Keyboard.capsLock
        interactive: false
        Glyph { text: Icons.capsLock; color: Theme.color.warning }
        Txt { text: "CAPS"; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2; color: Theme.color.warning }
    }

    // ── Game mode (only while on) ──────────────────────────────────────────
    Chip {
        visible: GameMode.active
        highlighted: true
        onClicked: GameMode.toggle()
        Glyph { text: Icons.gamepad; color: Theme.color.accent }
    }

    // ── Caffeine ───────────────────────────────────────────────────────────
    Chip {
        visible: Caffeine.available
        highlighted: Caffeine.active
        onClicked: Caffeine.toggle()

        Glyph {
            text: Icons.coffee
            color: Caffeine.active ? Theme.color.accent : Theme.color.textMuted
            opacity: Caffeine.busy ? 0.5 : 1
        }
    }

    // ── Network ────────────────────────────────────────────────────────────
    Chip {
        highlighted: ShellState.dashboardOpen && ShellState.dashboardSection === "network"
        onClicked: ShellState.showDashboard("network")

        Glyph {
            text: NetworkStatus.wifi ? Icons.wifi(NetworkStatus.strength)
                : NetworkStatus.wired ? Icons.ethernet : Icons.offline
            color: !NetworkStatus.connected ? Theme.color.accent
                 : NetworkStatus.limited ? Theme.color.warning
                 : Theme.color.textSecondary
        }

        Txt {
            text: NetworkStatus.wifi ? Math.round(NetworkStatus.strength * 100) + "%"
                : NetworkStatus.connected ? "ETH" : "OFF"
            color: NetworkStatus.connected ? Theme.color.textSecondary : Theme.color.accent
            font.pixelSize: Theme.size.small
        }
    }

    // ── Audio ──────────────────────────────────────────────────────────────
    Chip {
        visible: Audio.ready
        highlighted: ShellState.dashboardOpen && ShellState.dashboardSection === "audio"
        onClicked: ShellState.showDashboard("audio")
        onMiddleClicked: Quickshell.execDetached(Config.bar.audioClickCommand)
        onRightClicked: Audio.toggleMute()
        onScrolled: delta => Audio.adjust(delta * Audio.step)

        Glyph {
            text: Icons.volume(Audio.volume, Audio.muted)
            color: Audio.muted ? Theme.color.textMuted : Theme.color.text
        }

        Txt {
            text: Audio.muted ? "MUTE" : Math.round(Audio.volume * 100).toString()
            color: Audio.muted ? Theme.color.textMuted : Theme.color.text
            font.pixelSize: Theme.size.small
        }

        Glyph {
            visible: Audio.sourceMuted
            text: Icons.micOff
            color: Theme.color.accent
        }
    }

    // ── Battery ────────────────────────────────────────────────────────────
    Chip {
        id: batteryChip
        visible: Battery.available
        highlighted: ShellState.dashboardOpen && ShellState.dashboardSection === "power"
        onClicked: ShellState.showDashboard("power")
        // Power saver on / off (with a profile daemon).
        onRightClicked: Profiles.toggleSaver()

        readonly property color ink: Battery.critical ? Theme.color.accent
                                   : Battery.low ? Theme.color.warning
                                   : Battery.plugged ? Theme.color.text : Theme.color.textSecondary

        Glyph {
            text: Icons.battery(Battery.fraction, Battery.charging)
            color: batteryChip.ink
        }

        Txt {
            text: Battery.percent + "%"
            color: batteryChip.ink
            font.pixelSize: Theme.size.small
        }

        Glyph {
            visible: Profiles.saver
            text: Icons.profileSaver
            color: Theme.color.textMuted
        }
    }

    // ── Notifications ──────────────────────────────────────────────────────
    // Native center when the shell owns notifications, SwayNC otherwise.
    Chip {
        highlighted: ShellState.notificationsOpen
        onClicked: {
            if (Notifications.serverActive) ShellState.toggleOverlay("notifications");
            else Quickshell.execDetached(Config.bar.notificationsCommand);
        }
        onRightClicked: {
            if (Notifications.serverActive) Notifications.toggleDnd();
            else Quickshell.execDetached(["swaync-client", "-d"]);
        }
        // Popups out of the way; they stay in the center.
        onMiddleClicked: {
            if (Notifications.serverActive) Notifications.hideAll();
            else Quickshell.execDetached(["swaync-client", "--hide-all"]);
        }

        Glyph {
            text: Notifications.dnd ? Icons.bellOff : Notifications.unread > 0 ? Icons.bellBadge : Icons.bell
            color: Notifications.dnd ? Theme.color.textMuted
                 : Notifications.unread > 0 ? Theme.color.text : Theme.color.textSecondary
        }

        // Unread count: a small dot-matrix style badge, accent only while an
        // unread one is critical.
        Txt {
            visible: Notifications.unread > 0 && !Notifications.dnd
            text: Notifications.unread > 99 ? "99+" : Notifications.unread
            color: Notifications.unreadCritical ? Theme.color.accent : Theme.color.text
            font.pixelSize: Theme.size.small
        }
    }
}
