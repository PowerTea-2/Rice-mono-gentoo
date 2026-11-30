import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Right-hand status group: caffeine · network · audio · notifications.
// Glyphs are Font Awesome codepoints from Symbols Nerd Font Mono.
Row {
    id: root

    spacing: 0

    // ── Caffeine ───────────────────────────────────────────────────────────
    Chip {
        visible: Caffeine.available
        highlighted: Caffeine.active
        onClicked: Caffeine.toggle()

        Glyph {
            text: "\uf0f4"   // fa-coffee
            color: Caffeine.active ? Theme.color.accent : Theme.color.textMuted
            opacity: Caffeine.busy ? 0.5 : 1
        }
    }

    // ── Network ────────────────────────────────────────────────────────────
    Chip {
        highlighted: ShellState.dashboardOpen && ShellState.dashboardSection === "network"
        onClicked: ShellState.showDashboard("network")

        Glyph {
            text: NetworkStatus.wifi ? "\uf1eb"        // fa-wifi
                : NetworkStatus.wired ? "\uf0e8"       // fa-sitemap (wired)
                : "\uf127"                       // fa-chain-broken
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
            text: Audio.muted ? "\uf026"                 // fa-volume-off
                : Audio.volume < 0.34 ? "\uf027"          // fa-volume-down
                : "\uf028"                                // fa-volume-up
            color: Audio.muted ? Theme.color.textMuted : Theme.color.text
        }

        Txt {
            text: Audio.muted ? "MUTE" : Math.round(Audio.volume * 100).toString()
            color: Audio.muted ? Theme.color.textMuted : Theme.color.text
            font.pixelSize: Theme.size.small
        }

        Glyph {
            visible: Audio.sourceMuted
            text: "\uf131"   // fa-microphone-slash
            color: Theme.color.accent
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

        Glyph {
            text: Notifications.dnd ? "\uf1f6" : "\uf0f3"   // fa-bell-slash / fa-bell
            color: Notifications.dnd ? Theme.color.textMuted
                 : Notifications.unread > 0 ? Theme.color.text : Theme.color.textSecondary
        }

        // Unread count: a small dot-matrix style badge, accent only for critical.
        Txt {
            visible: Notifications.unread > 0 && !Notifications.dnd
            text: Notifications.unread > 99 ? "99+" : Notifications.unread
            color: Notifications.entries.some(e => e.critical) ? Theme.color.accent : Theme.color.text
            font.pixelSize: Theme.size.small
        }
    }
}
