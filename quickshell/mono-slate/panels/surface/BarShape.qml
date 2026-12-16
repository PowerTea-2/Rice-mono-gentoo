import QtQuick
import QtQuick.Shapes
import qs.core

// The bar's material as one outline: the strip across the top and, while
// the notification drawer is out, a sheet hanging from its right end. A
// concave fillet joins the two and the sheet's free corner is rounded, so
// the drawer reads as part of the bar, not a window on top of it.
// Coordinates are the surface's (full screen).
Shape {
    id: root

    property real barTop: 0
    property real barHeight: Theme.barHeight
    property real drawerWidth: 0
    property real drawerHeight: 0
    property real cornerRadius: Theme.radius > 0 ? Theme.radius + 6 : 0
    property real filletRadius: Theme.radius > 0 ? Theme.radius + 4 : 0

    readonly property real yb: barTop + barHeight
    readonly property real dh: Math.max(0, drawerHeight)
    // Collapsed: park the (empty) drawer at the screen edge.
    readonly property real xl: dh > 0.5 ? width - drawerWidth : width
    // The curves shrink with a short drawer (opening, closing).
    readonly property real f: Math.max(0, Math.min(filletRadius, dh / 2, drawerWidth / 4))
    readonly property real r: Math.max(0, Math.min(cornerRadius, dh - f, drawerWidth / 2))

    preferredRendererType: Shape.CurveRenderer

    // Fill: strip, right edge down, drawer bottom, rounded free corner,
    // drawer left edge up, fillet into the strip's bottom edge.
    ShapePath {
        fillColor: Theme.barBackground
        strokeColor: "transparent"
        strokeWidth: 0

        startX: 0; startY: root.barTop
        PathLine { x: root.width; y: root.barTop }
        PathLine { x: root.width; y: root.yb + root.dh }
        PathLine { x: root.xl + root.r; y: root.yb + root.dh }
        PathArc { x: root.xl; y: root.yb + root.dh - root.r; radiusX: root.r; radiusY: root.r }
        PathLine { x: root.xl; y: root.yb + root.f }
        PathArc {
            x: root.xl - root.f; y: root.yb
            radiusX: root.f; radiusY: root.f
            direction: PathArc.Counterclockwise
        }
        PathLine { x: 0; y: root.yb }
        PathLine { x: 0; y: root.barTop }
    }

    // Hairline along the open edges (none along the screen edges), half a
    // pixel inside the fill so a 1 px line stays crisp.
    ShapePath {
        fillColor: "transparent"
        strokeColor: Theme.hairline > 0 ? Theme.color.border : "transparent"
        strokeWidth: Math.max(1, Theme.hairline)
        capStyle: ShapePath.FlatCap
        joinStyle: ShapePath.RoundJoin

        startX: 0; startY: root.yb - 0.5
        PathLine { x: root.xl - root.f; y: root.yb - 0.5 }
        PathArc {
            x: root.xl + 0.5; y: root.yb + root.f
            radiusX: root.f + 0.5; radiusY: root.f + 0.5
        }
        PathLine { x: root.xl + 0.5; y: root.yb + root.dh - root.r }
        PathArc {
            x: root.xl + root.r; y: root.yb + root.dh - 0.5
            radiusX: Math.max(0, root.r - 0.5); radiusY: Math.max(0, root.r - 0.5)
            direction: PathArc.Counterclockwise
        }
        PathLine { x: root.width; y: root.yb + root.dh - 0.5 }
    }
}
