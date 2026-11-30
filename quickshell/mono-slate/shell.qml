//@ pragma UseQApplication

// MONO SLATE — Technology, without the noise.
// Entry point. Presentation lives in panels/, shared state in core/,
// integrations in services/.

import QtQuick
import Quickshell
import qs.core
import qs.panels.bar

ShellRoot {
    // One bar per connected screen; follows hotplug automatically.
    Variants {
        model: Quickshell.screens
        delegate: Bar {}
    }

    ShellIpc {}
}
