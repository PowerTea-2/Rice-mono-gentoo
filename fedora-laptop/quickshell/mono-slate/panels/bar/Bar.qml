import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core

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

    BarContent {
        id: content

        anchors.fill: parent
        monitor: Hyprland.monitorFor(bar.modelData)
        barWindow: bar
    }
}
