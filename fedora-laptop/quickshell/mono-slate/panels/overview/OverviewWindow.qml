import QtQuick
import Quickshell.Wayland
import Quickshell.Widgets
import qs.core
import qs.components
import "layout.js" as Layout

// One window in the overview: its picture (captured from the compositor),
// on its way from where the window is (progress 0) to its place in the
// grid (progress 1), with its app and title underneath.
//   click         focus it (the overview closes)
//   middle click  close it; so does the × that hover shows
//   drag          onto a workspace along the top: move it there
Item {
    id: root

    required property var modelData     // HyprlandToplevel
    required property var view          // OverviewContent

    readonly property int slot: view.toplevels.indexOf(modelData)
    readonly property var from: view.real[slot] ?? null
    readonly property var to: view.grid[slot] ?? null
    readonly property var rect: from && to ? Layout.mix(from, to, view.progress) : null
    readonly property string address: modelData.address

    readonly property var ipc: modelData.lastIpcObject
    readonly property string rawClass: ipc && ipc.class ? ipc.class : ""
    // Reverse-DNS app ids read better as their last part (as in the bar).
    readonly property string appClass: /^[\w-]+(\.[\w-]+)+$/.test(rawClass) ? rawClass.slice(rawClass.lastIndexOf(".") + 1) : rawClass

    readonly property bool selected: view.interactive && view.selected === slot
    readonly property bool hovered: mouse.containsMouse || closeArea.containsMouse

    // Pointer drag, in the overview's coordinates.
    property bool dragging: false
    property bool dragged: false
    property point pressAt
    property real dragX: 0
    property real dragY: 0
    // Where it was picked up (its own coordinates): it shrinks around that
    // point, so it stays under the pointer.
    property point grab: Qt.point(width / 2, height / 2)
    // Dropped on a workspace: on its way into the tile, then moved.
    property bool leaving: false
    property real away: 1
    property real appear: 1
    // Lifted while dragged; over a workspace, about the tile's size.
    readonly property real liftGoal: !(dragging || leaving) ? 1
        : view.dropHover !== "" || leaving ? Math.min(0.85, view.tileWidth * 1.4 / Math.max(1, width))
        : 0.85
    property real lift: liftGoal
    Behavior on lift { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }

    // Grid changes (a window opens or closes) glide once fully open; while
    // the overview opens or closes the rects follow the progress directly.
    readonly property bool glide: view.settled && !dragging && !leaving

    visible: rect !== null
    x: (rect ? rect.x : 0) + dragX
    y: (rect ? rect.y : 0) + dragY
    width: rect ? rect.w : 0
    height: rect ? rect.h : 0
    z: dragging || leaving ? 3 : view.raised === address ? 2 : selected ? 1 : 0
    opacity: appear * away
    transform: Scale {
        origin.x: root.grab.x
        origin.y: root.grab.y
        xScale: root.lift
        yScale: root.lift
    }

    Behavior on x { enabled: root.glide; NumberAnimation { duration: Motion.layout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveStandard } }
    Behavior on y { enabled: root.glide; NumberAnimation { duration: Motion.layout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveStandard } }
    Behavior on width { enabled: root.glide; NumberAnimation { duration: Motion.layout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveStandard } }
    Behavior on height { enabled: root.glide; NumberAnimation { duration: Motion.layout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveStandard } }

    // A window that turns up while the overview is open fades in.
    Component.onCompleted: if (view.settled && Motion.enabled) entrance.start()
    NumberAnimation {
        id: entrance
        target: root
        property: "appear"
        from: 0
        to: 1
        duration: Motion.small
        easing.type: Easing.OutCubic
    }

    // Into the tile's centre, fading, then moved there.
    function drop(target: string) {
        const c = view.tileCenter(target);
        leaving = true;
        // Where the middle of the shrunken picture is, relative to x / y.
        const mx = grab.x + (width / 2 - grab.x) * lift;
        const my = grab.y + (height / 2 - grab.y) * lift;
        leave.destination = target;
        leave.toX = c.x - (rect.x + mx);
        leave.toY = c.y - (rect.y + my);
        leave.start();
    }

    SequentialAnimation {
        id: leave

        property string destination
        property real toX
        property real toY

        ParallelAnimation {
            NumberAnimation { target: root; property: "dragX"; to: leave.toX; duration: Motion.small; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "dragY"; to: leave.toY; duration: Motion.small; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "away"; to: 0; duration: Motion.small; easing.type: Easing.InCubic }
        }
        ScriptAction { script: { root.view.moveWindow(root.address, leave.destination); comeBack.restart(); } }
    }

    // The window normally leaves this workspace (and this delegate goes
    // with it); if Hyprland refused the move, it reappears in its place.
    Timer {
        id: comeBack
        interval: 1500
        onTriggered: {
            root.leaving = false;
            root.dragX = 0;
            root.dragY = 0;
            root.away = 1;
        }
    }

    ClippingRectangle {
        id: frame

        anchors.fill: parent
        radius: Theme.radius
        color: "transparent"

        // Until the first frame arrives (or without capture support).
        Rectangle {
            anchors.fill: parent
            color: Theme.color.elevated
            visible: !shot.hasContent
            opacity: Math.min(1, root.view.progress * 2)

            Txt {
                anchors.centerIn: parent
                role: "display"
                text: root.appClass.slice(0, 1).toUpperCase()
                color: Theme.color.textMuted
                font.pixelSize: Math.max(Theme.size.title, Math.min(parent.height * 0.4, 72))
            }
        }

        ScreencopyView {
            id: shot

            anchors.fill: parent
            captureSource: root.view.active ? root.modelData.wayland : null
            live: root.view.live
            visible: hasContent
        }
    }

    // Outline: the selection (keys or hover) in full white.
    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: "transparent"
        opacity: root.view.progress
        border.width: root.selected ? 2 : Theme.hairline
        border.color: root.selected ? Theme.color.text : root.hovered ? Theme.color.borderStrong : Theme.color.border
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.view.interactive && !root.leaving
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        onEntered: root.view.selected = root.slot
        onPressed: e => {
            root.dragged = false;
            if (e.button !== Qt.LeftButton) return;
            root.pressAt = mapToItem(root.view, e.x, e.y);
            root.grab = Qt.point(e.x, e.y);
        }
        onPositionChanged: e => {
            if (!(e.buttons & Qt.LeftButton)) return;
            const p = mapToItem(root.view, e.x, e.y);
            if (!root.dragging && Math.hypot(p.x - root.pressAt.x, p.y - root.pressAt.y) < 6) return;
            root.dragging = true;
            root.dragged = true;
            root.dragX = p.x - root.pressAt.x;
            root.dragY = p.y - root.pressAt.y;
            root.view.dropHover = root.view.tileAt(p.x, p.y);
        }
        onReleased: e => {
            if (e.button !== Qt.LeftButton || !root.dragging) return;
            const p = mapToItem(root.view, e.x, e.y);
            const target = root.view.tileAt(p.x, p.y);
            root.dragging = false;
            root.view.dropHover = "";
            if (target !== "" && target !== root.view.currentTarget) {
                root.drop(target);
            } else {
                // Back to its place (glides: dragging is off again).
                root.dragX = 0;
                root.dragY = 0;
            }
        }
        onCanceled: {
            root.dragging = false;
            root.view.dropHover = "";
            root.dragX = 0;
            root.dragY = 0;
        }
        onClicked: e => {
            if (root.dragged) return;
            if (e.button === Qt.MiddleButton) root.view.closeWindow(root.address);
            else root.view.activate(root.slot);
        }
    }

    // Close, at the top-left corner.
    Rectangle {
        id: closeButton

        x: -width / 3
        y: -height / 3
        width: 22
        height: 22
        radius: 11
        color: closeArea.containsMouse ? Theme.color.accent : Theme.color.background
        border.width: 1
        border.color: closeArea.containsMouse ? Theme.color.accent : Theme.color.borderStrong
        opacity: root.hovered && root.view.interactive && !root.dragging && !root.leaving ? 1 : 0
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: Motion.hover } }

        Glyph {
            anchors.centerIn: parent
            text: Icons.close
            font.pixelSize: Theme.size.small
            color: closeArea.containsMouse ? Theme.color.text : Theme.color.textSecondary
        }

        MouseArea {
            id: closeArea

            anchors.fill: parent
            anchors.margins: -4
            enabled: root.view.interactive
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.view.closeWindow(root.address)
        }
    }

    // App and title, fading in over the last stretch of the opening.
    Column {
        anchors.top: parent.bottom
        anchors.topMargin: Theme.space.m
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(parent.width, 96)
        spacing: Theme.space.xs
        opacity: root.dragging || root.leaving ? 0 : Math.max(0, (root.view.progress - 0.6) / 0.4)

        Behavior on opacity { enabled: root.view.settled; NumberAnimation { duration: Motion.hover } }

        Txt {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.appClass.toUpperCase()
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.2
            visible: text !== ""
        }
        Txt {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "sans"
            text: root.modelData.title
            color: root.selected ? Theme.color.text : Theme.color.textSecondary
            font.pixelSize: Theme.size.small
        }
    }
}
