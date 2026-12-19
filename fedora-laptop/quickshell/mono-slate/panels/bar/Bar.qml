import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services

// Top bar layer surface for a single screen.
PanelWindow {
    id: bar

    required property ShellScreen modelData

    screen: modelData
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    exclusiveZone: Theme.barHeight
    color: "transparent"

    WlrLayershell.namespace: "mono-slate-bar"
    WlrLayershell.layer: WlrLayer.Top

    // Compositor blur behind the bar (ext-background-effect-v1). No-op where
    // unsupported; the bar stays legible thanks to its high base opacity.
    BackgroundEffect.blurRegion: Config.appearance.blur ? blurRegion : null
    Region { id: blurRegion; item: content }

    // OLED (BurnIn): drift sideways only (the window is exactly the bar's
    // height) and dim while idle.
    property real level: BurnIn.level
    Behavior on level { NumberAnimation { duration: BurnIn.dimmed ? Motion.d(1200) : Motion.small; easing.type: Easing.InOutQuad } }

    BarContent {
        id: content

        x: BurnIn.dx
        width: parent.width
        height: parent.height
        opacity: bar.level
        monitor: Hyprland.monitorFor(bar.modelData)
        barWindow: bar
    }
}
