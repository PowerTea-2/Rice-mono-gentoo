//@ pragma UseQApplication
// Known-harmless Qt log categories are filtered via `--log-rules` in
// bin/mono-slate-shell (an Env pragma is applied after logging is set up).

// MONO SLATE — Technology, without the noise.
// Entry point. Presentation lives in panels/, shared state in core/,
// integrations in services/.

import QtQuick
import Quickshell
import qs.core
import qs.panels.bar
import qs.panels.launcher
import qs.panels.dashboard
import qs.panels.notifications
import qs.panels.osd
import qs.panels.session
import qs.panels.settings
import qs.panels.desktop

ShellRoot {
    // No live reload: a `git pull` would otherwise swap code inside the
    // running process. Updates apply on `mono-slate-shell restart`.
    settings.watchFiles: false

    // One bar per connected screen; follows hotplug automatically.
    Variants {
        model: Quickshell.screens
        delegate: Bar {}
    }

    // Optional wallpaper clock (off by default).
    Variants {
        model: Quickshell.screens
        delegate: DesktopClock {}
    }

    // Single overlay surface, placed on the focused monitor when opened.
    Launcher {}
    Dashboard {}
    NotificationCenter {}
    NotificationPopups {}
    Osd {}
    SessionMenu {}
    SettingsWindow {}

    ShellIpc {}
}
