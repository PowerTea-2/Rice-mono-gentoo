import QtQuick
import qs.core

// Base text. Defaults to the technical monospace voice; set `role` for others.
//   role: "mono" | "sans" | "display" | "icon"
Text {
    id: root

    property string role: "mono"
    property bool animateColor: true

    color: Theme.color.text
    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
    font.family: role === "sans" ? Theme.font.sans
               : role === "display" ? Theme.font.display
               : role === "icon" ? Theme.font.icons
               : Theme.font.mono
    font.pixelSize: role === "icon" ? Theme.size.icon : Theme.size.body
    font.letterSpacing: role === "mono" ? 0.4 : 0

    Behavior on color {
        enabled: root.animateColor
        ColorAnimation { duration: Motion.hover; easing.type: Easing.OutCubic }
    }
}
