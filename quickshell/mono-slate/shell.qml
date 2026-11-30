//@ pragma UseQApplication

// MONO SLATE — Technology, without the noise.
// Entry point. Presentation lives in panels/, shared state in core/,
// integrations in services/.

import QtQuick
import Quickshell
import qs.core
import qs.panels.bar
import qs.panels.launcher
import qs.panels.dashboard

ShellRoot {
    // One bar per connected screen; follows hotplug automatically.
    Variants {
        model: Quickshell.screens
        delegate: Bar {}
    }

    // Single overlay surface, placed on the focused monitor when opened.
    Launcher {}
    Dashboard {}

    ShellIpc {}
}
