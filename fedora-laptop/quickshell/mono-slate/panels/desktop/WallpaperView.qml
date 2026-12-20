import QtQuick
import qs.core
import qs.services

// The wallpaper: the picture from settings over black. A new one is
// decoded off the UI thread at the screen's size, then fades in over the
// old one, which is let go once covered. Back to black fades out.
Item {
    id: root

    property string path: Wallpapers.current            // "" is black
    property size decodeSize: Qt.size(width, height)
    readonly property real dim: Math.max(0, Math.min(0.8, Config.wallpaper.dim))
    // Something to draw (the window can unmap otherwise).
    readonly property bool showing: path !== "" || a.opacity > 0 || b.opacity > 0

    property int front: -1     // slot on top: 0, 1, or -1 for black
    property int prev: -1      // the slot it covers while fading in
    property int waiting: -1   // the slot loading the next picture
    readonly property real frontOpacity: front === 0 ? a.opacity : front === 1 ? b.opacity : 0
    // For the logic check.
    readonly property Image slotA: a
    readonly property Image slotB: b

    function show() {
        if (path === "") {
            waiting = -1;
            prev = front;
            front = -1;
            return;
        }
        const slot = front === 0 ? 1 : 0;
        const img = slot === 0 ? a : b;
        const src = "file://" + path;
        waiting = slot;
        if (img.source.toString() === src && img.status === Image.Ready) loaded(slot, img);
        else img.source = src;
    }
    onPathChanged: show()
    Component.onCompleted: show()

    function loaded(slot, img) {
        if (slot !== waiting) return;
        if (img.status === Image.Ready) {
            waiting = -1;
            prev = front;
            front = slot;
        } else if (img.status === Image.Error) {
            waiting = -1;
            img.source = "";
            console.warn("[mono-slate] wallpaper: can't load " + path);
        }
    }

    component Slot: Image {
        id: img
        required property int slot
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: root.decodeSize
        asynchronous: true
        cache: false
        z: root.front === slot ? 1 : 0
        // The covered picture stays until the new one is fully in.
        opacity: root.front === slot || (root.front >= 0 && root.prev === slot && root.frontOpacity < 1) ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Motion.d(600); easing.type: Easing.InOutQuad } }
        onStatusChanged: root.loaded(slot, img)
        onOpacityChanged: if (opacity === 0 && root.front !== slot && root.waiting !== slot) source = ""
    }
    Slot { id: a; slot: 0 }
    Slot { id: b; slot: 1 }

    Rectangle {
        anchors.fill: parent
        z: 2
        color: "black"
        opacity: root.dim
        visible: root.dim > 0 && root.showing
    }
}
