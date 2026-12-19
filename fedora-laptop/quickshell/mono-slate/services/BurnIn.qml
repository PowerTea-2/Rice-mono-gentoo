pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// OLED burn-in guard for what stays on screen for hours: the bar's contents
// and the resting island.
//
// Pixel shift: every few minutes they move to the next point of a small
// orbit, one pixel at a time, never more than 2 px sideways or 1 px up or
// down. No edge sits on the same pixels for long, and a 1 px step is too
// small to notice.
//
// Idle dim: after a while without input (ext-idle-notify, inhibitors
// ignored: a playing video doesn't count as input) they dim. Any input
// brings them back.
Singleton {
    id: root

    // Every point of x -2..2, y -1..1 once, each a 1 px step (straight or
    // diagonal) from the one before, and the last one next to the first.
    readonly property var orbit: [
        [0, 0], [1, -1], [2, -1], [2, 0], [1, 0], [2, 1], [1, 1], [0, 1],
        [-1, 1], [-2, 1], [-2, 0], [-1, 0], [-2, -1], [-1, -1], [0, -1]
    ]
    property int step: 0
    readonly property bool shifting: Config.oled.pixelShift
    readonly property int dx: shifting ? orbit[step % orbit.length][0] : 0
    readonly property int dy: shifting ? orbit[step % orbit.length][1] : 0

    readonly property bool dimming: Config.oled.idleDimSeconds > 0
    readonly property bool dimmed: dimming && idle.isIdle
    // Opacity for static contents.
    readonly property real level: dimmed ? Math.max(0.1, Math.min(1, Config.oled.idleDimOpacity)) : 1

    // For checks.
    readonly property IdleMonitor monitor: idle

    function advance() { step = (step + 1) % orbit.length; }

    Timer {
        interval: Math.max(1, Config.oled.pixelShiftMinutes) * 60000
        running: root.shifting
        repeat: true
        onTriggered: root.advance()
    }

    IdleMonitor {
        id: idle
        enabled: root.dimming
        timeout: Math.max(1, Config.oled.idleDimSeconds)
        respectInhibitors: false
    }
}
