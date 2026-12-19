import QtQuick
import QtQuick.Shapes
import qs.core

// The bar's material as one outline: the strip across the top, the island
// where it reaches below the strip, and the notification drawer hanging from
// the strip's right end. Concave fillets join each to the strip and their
// free corners are rounded, so the island and the drawer read as the bar
// changing shape, not as windows on top of it: one fill, one hairline.
// Coordinates are the surface's (full screen).
Shape {
    id: root

    property real barTop: 0
    property real barHeight: Theme.barHeight
    property real drawerWidth: 0
    property real drawerHeight: 0
    // The island's span and how far it reaches below the strip
    // (SurfaceContent); its free corners follow its own radius.
    property real islandX: 0
    property real islandWidth: 0
    property real islandHang: 0
    property real islandRadius: 0
    property real cornerRadius: Theme.radius > 0 ? Theme.radius + 6 : 0
    property real filletRadius: Theme.radius > 0 ? Theme.radius + 4 : 0

    readonly property real yb: barTop + barHeight

    // Drawer. Collapsed: parked at the screen's right edge.
    readonly property real dh: Math.max(0, drawerHeight)
    readonly property real xl: dh > 0.5 ? width - drawerWidth : width
    // The curves shrink with a short drawer (opening, closing).
    readonly property real f: Math.max(0, Math.min(filletRadius, dh / 2, drawerWidth / 4))
    readonly property real r: Math.max(0, Math.min(cornerRadius, dh - f, drawerWidth / 2))

    // Island. Inside the strip: parked off the left edge, out of sight.
    readonly property bool islandOut: islandHang >= 0.5 && islandWidth > 1
    readonly property real ix0: islandOut ? islandX : -64
    readonly property real ix1: islandOut ? islandX + islandWidth : -64
    readonly property real ib: yb + (islandOut ? islandHang : 0)
    // Same rules as the drawer: curves shrink while it barely reaches out.
    readonly property real fi: Math.max(0, Math.min(filletRadius, (ib - yb) / 2, (ix1 - ix0) / 4))
    readonly property real ci: Math.max(0, Math.min(islandRadius, ib - yb - fi, (ix1 - ix0) / 2))
    // The hairline's corner, at least its half-pixel inset.
    readonly property real ch: Math.max(ci, 0.5)

    preferredRendererType: Shape.CurveRenderer

    // Fill: strip; drawer (right edge down, bottom, rounded free corner, left
    // edge up, fillet into the strip); island (fillet down its right side,
    // rounded bottom corners, up its left side, fillet into the strip).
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
        PathLine { x: root.ix1 + root.fi; y: root.yb }
        PathArc {
            x: root.ix1; y: root.yb + root.fi
            radiusX: root.fi; radiusY: root.fi
            direction: PathArc.Counterclockwise
        }
        PathLine { x: root.ix1; y: root.ib - root.ci }
        PathArc { x: root.ix1 - root.ci; y: root.ib; radiusX: root.ci; radiusY: root.ci }
        PathLine { x: root.ix0 + root.ci; y: root.ib }
        PathArc { x: root.ix0; y: root.ib - root.ci; radiusX: root.ci; radiusY: root.ci }
        PathLine { x: root.ix0; y: root.yb + root.fi }
        PathArc {
            x: root.ix0 - root.fi; y: root.yb
            radiusX: root.fi; radiusY: root.fi
            direction: PathArc.Counterclockwise
        }
        PathLine { x: 0; y: root.yb }
        PathLine { x: 0; y: root.barTop }
    }

    // Hairline along the open edges (none along the screen edges), half a
    // pixel inside the fill so a 1 px line stays crisp: the strip's bottom,
    // around the island, on to the drawer and around it.
    ShapePath {
        fillColor: "transparent"
        strokeColor: Theme.hairline > 0 ? Theme.color.border : "transparent"
        strokeWidth: Math.max(1, Theme.hairline)
        capStyle: ShapePath.FlatCap
        joinStyle: ShapePath.RoundJoin

        startX: 0; startY: root.yb - 0.5
        PathLine { x: root.ix0 - root.fi; y: root.yb - 0.5 }
        PathArc {
            x: root.ix0 + 0.5; y: root.yb + root.fi
            radiusX: root.fi + 0.5; radiusY: root.fi + 0.5
        }
        PathLine { x: root.ix0 + 0.5; y: root.ib - root.ch }
        PathArc {
            x: root.ix0 + root.ch; y: root.ib - 0.5
            radiusX: root.ch - 0.5; radiusY: root.ch - 0.5
            direction: PathArc.Counterclockwise
        }
        PathLine { x: root.ix1 - root.ch; y: root.ib - 0.5 }
        PathArc {
            x: root.ix1 - 0.5; y: root.ib - root.ch
            radiusX: root.ch - 0.5; radiusY: root.ch - 0.5
            direction: PathArc.Counterclockwise
        }
        PathLine { x: root.ix1 - 0.5; y: root.yb + root.fi }
        PathArc {
            x: root.ix1 + root.fi; y: root.yb - 0.5
            radiusX: root.fi + 0.5; radiusY: root.fi + 0.5
        }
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
