//@ pragma UseQApplication
// Silence two known-harmless Qt categories so real warnings stand out:
// text-input-v3 focus bookkeeping between layer surfaces, and malformed SVGs
// in the system icon theme. Nothing else is filtered.
//@ pragma Env QT_LOGGING_RULES = qt.qpa.wayland.textinput.warning=false;qt.svg.warning=false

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

ShellRoot {
    // No live reload: a `git pull` would otherwise swap code inside the
    // running process. Updates apply on `mono-slate-shell restart`.
    settings.watchFiles: false

    // One bar per connected screen; follows hotplug automatically.
    Variants {
        model: Quickshell.screens
        delegate: Bar {}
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
