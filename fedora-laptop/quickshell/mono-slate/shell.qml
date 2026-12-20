//@ pragma UseQApplication
// Known-harmless Qt log categories are filtered via `--log-rules` in
// bin/mono-slate-shell (an Env pragma is applied after logging is set up).

// MONO SLATE — Technology, without the noise.
// Entry point. Presentation lives in panels/, shared state in core/,
// integrations in services/.

import QtQuick
import Quickshell
import qs.core
import qs.services
import qs.panels.bar
import qs.panels.launcher
import qs.panels.dashboard
import qs.panels.notifications
import qs.panels.osd
import qs.panels.overview
import qs.panels.session
import qs.panels.settings
import qs.panels.desktop
import qs.panels.surface

ShellRoot {
    // No live reload: a `git pull` would otherwise swap code inside the
    // running process. Updates apply on `mono-slate-shell restart`.
    settings.watchFiles: false

    // Island layout (Settings → Bar → Style): one surface per screen holds
    // the bar, the dynamic island and the notification drawer. Follows
    // hotplug automatically.
    Variants {
        model: ShellState.islandMode ? Quickshell.screens : []
        delegate: Surface {}
    }

    // Classic layout: one bar per screen plus separate panel windows, each
    // placed on the focused monitor when opened.
    Variants {
        model: ShellState.islandMode ? [] : Quickshell.screens
        delegate: Bar {}
    }
    LazyLoader {
        active: !ShellState.islandMode
        component: Scope {
            Launcher {}
            Dashboard {}
            NotificationCenter {}
            NotificationPopups {}
            Osd {}
            SessionMenu {}
        }
    }

    // The wallpaper (Super + B picks it; black until then).
    Variants {
        model: Quickshell.screens
        delegate: Wallpaper {}
    }

    // Optional wallpaper clock (off by default).
    Variants {
        model: Quickshell.screens
        delegate: DesktopClock {}
    }

    SettingsWindow {}

    // Mission Control (both layouts): four fingers up, Super+O.
    Overview {}

    ShellIpc {}

    // Touchpad gestures (services/Gestures.qml): nothing else references
    // the singleton, so create it here to listen from the start.
    readonly property var gestures: Gestures
}
