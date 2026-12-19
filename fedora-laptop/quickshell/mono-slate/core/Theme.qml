pragma Singleton

import QtQuick
import Quickshell

// Design tokens. Components read only from here, never hardcode values.
Singleton {
    id: root

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }

    // ── Palette ────────────────────────────────────────────────────────────
    // Layered charcoal, tuned for LCD: steps are ~7 L* apart so surfaces
    // separate without relying on pure black.
    readonly property QtObject color: QtObject {
        readonly property color background: "#101010"
        readonly property color surface: "#171717"
        readonly property color elevated: "#202020"
        readonly property color subtle: "#252525"
        readonly property color border: "#333333"
        readonly property color borderStrong: "#474747"

        readonly property color text: "#EEEEEE"
        readonly property color textSecondary: "#A0A0A0"
        readonly property color textMuted: "#707070"
        readonly property color textDisabled: "#4A4A4A"

        readonly property color accent: Config.appearance.accent
        readonly property color success: "#A6C48A"
        readonly property color warning: "#E2B866"
        readonly property color error: "#D76B6B"
    }

    // Translucent surface variants, derived from configured opacity.
    readonly property real panelOpacity: clamp(Config.appearance.panelOpacity, 0.5, 1.0)
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }
    readonly property color barBackground: alpha(color.background, panelOpacity)
    readonly property color panelBackground: alpha(color.surface, clamp(panelOpacity + 0.04, 0.5, 1.0))

    // ── Geometry ───────────────────────────────────────────────────────────
    readonly property int radius: clamp(Config.appearance.radius, 0, 12)
    readonly property int radiusSmall: Math.max(0, radius - 2)
    readonly property int hairline: Config.appearance.borders ? 1 : 0

    readonly property QtObject space: QtObject {
        readonly property int xs: 2
        readonly property int s: 4
        readonly property int m: 8
        readonly property int l: 12
        readonly property int xl: 16
        readonly property int xxl: 24
    }

    // ── Typography ─────────────────────────────────────────────────────────
    readonly property real fontScale: clamp(Config.typography.scale, 0.8, 1.4)
    readonly property QtObject font: QtObject {
        readonly property string display: Config.typography.display
        readonly property string mono: Config.typography.mono
        readonly property string sans: Config.typography.sans
        readonly property string icons: Config.typography.icons
    }

    // Pixel sizes, scaled by the configured typography scale.
    readonly property QtObject size: QtObject {
        readonly property int tiny: Math.round(9 * root.fontScale)
        readonly property int small: Math.round(11 * root.fontScale)
        readonly property int body: Math.round(12 * root.fontScale)
        readonly property int label: Math.round(13 * root.fontScale)
        readonly property int title: Math.round(16 * root.fontScale)
        readonly property int display: Math.round(18 * root.fontScale)
        readonly property int hero: Math.round(48 * root.fontScale)
        readonly property int icon: Math.round(14 * root.fontScale)
    }

    // A font family is usable if Qt knows it (case-insensitive).
    readonly property var _families: Qt.fontFamilies().map(f => f.toLowerCase())
    function fontExists(name) { return _families.indexOf(String(name).toLowerCase()) >= 0; }

    // ── Bar ────────────────────────────────────────────────────────────────
    readonly property int barHeight: clamp(Config.bar.height, 24, 48)
}
