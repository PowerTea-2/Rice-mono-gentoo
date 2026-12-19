import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.components
import qs.services

// Optional clock on the wallpaper (one per screen), below all windows.
// Click-through (empty input mask). Off by default: Settings → Desktop clock.
PanelWindow {
    id: win

    required property ShellScreen modelData
    readonly property string pos: Config.desktopClock.position   // top-left | bottom-left | center | top-right | bottom-right

    screen: modelData
    visible: Config.desktopClock.enabled
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    anchors {
        top: win.pos.startsWith("top")
        bottom: win.pos.startsWith("bottom")
        left: win.pos.endsWith("left")
        right: win.pos.endsWith("right")
    }
    // OLED (BurnIn): large static digits, so a wider drift (6 px a step,
    // inside a 24 × 12 px box) and the idle dim.
    readonly property int driftX: (BurnIn.dx + 2) * 6
    readonly property int driftY: (BurnIn.dy + 1) * 6
    margins {
        top: Config.desktopClock.margin + win.driftY
        bottom: Config.desktopClock.margin + 12 - win.driftY
        left: Config.desktopClock.margin + win.driftX
        right: Config.desktopClock.margin + 24 - win.driftX
    }

    WlrLayershell.namespace: "mono-slate-desktop-clock"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    SystemClock { id: clock; precision: SystemClock.Minutes }

    property real level: BurnIn.level
    Behavior on level { NumberAnimation { duration: BurnIn.dimmed ? Motion.d(1200) : Motion.small; easing.type: Easing.InOutQuad } }

    Column {
        id: content
        opacity: win.level
        readonly property real s: Math.max(0.5, Math.min(2, Config.desktopClock.scale))
        readonly property int align: win.pos.endsWith("right") ? Text.AlignRight
                                   : win.pos === "center" ? Text.AlignHCenter : Text.AlignLeft
        spacing: 4 * s

        Txt {
            width: Math.max(implicitWidth, date.implicitWidth)
            horizontalAlignment: content.align
            role: "display"
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.pixelSize: 120 * content.s
            font.weight: Font.Bold
            color: Theme.alpha(Theme.color.text, 0.92)
            animateColor: false
        }

        Txt {
            id: date
            width: Math.max(implicitWidth, parent.children[0].implicitWidth)
            horizontalAlignment: content.align
            text: (Qt.formatDateTime(clock.date, "dddd  /  dd MMMM").toUpperCase()
                   + (Weather.enabled && !isNaN(Weather.temperature) ? "  /  " + Math.round(Weather.temperature) + "°" : ""))
            color: Theme.alpha(Theme.color.text, 0.6)
            font.pixelSize: 14 * content.s
            font.letterSpacing: 2 * content.s
            animateColor: false
        }
    }
}
