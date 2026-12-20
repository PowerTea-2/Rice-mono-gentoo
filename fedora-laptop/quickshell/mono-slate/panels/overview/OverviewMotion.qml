import QtQuick
import qs.core
import qs.services

// How far the overview is open, 0 (the desktop) to 1 (every window laid
// out). While four fingers move it follows them: up from the desktop opens
// it, down from the overview closes it. Otherwise it settles where the
// overlay says, from wherever the fingers left it. Kept apart from the
// window (Overview.qml) so the logic check can drive it offscreen.
Item {
    id: root

    readonly property bool open: ShellState.overlay === "overview"
    readonly property bool opening: Gestures.active === "overview" && ShellState.overlay === ""
    readonly property bool closing: Gestures.active === "dashboard" && open
    readonly property bool tracking: opening || closing

    readonly property real goal: opening ? Gestures.progress
                               : closing ? 1 - Gestures.progress
                               : open ? 1 : 0
    property real progress: 0
    // Anything to draw: the window maps while this is true.
    readonly property bool shown: open || tracking || progress > 0

    onGoalChanged: sync()
    onTrackingChanged: sync()

    function sync() {
        settle.stop();
        const distance = Math.abs(goal - progress);
        const duration = Math.round((goal > progress ? Motion.panel : Motion.dismiss) * Math.max(0.4, distance));
        if (tracking || distance < 0.001 || duration <= 0) {
            progress = goal;
            return;
        }
        settle.from = progress;
        settle.to = goal;
        settle.duration = duration;
        settle.start();
    }

    NumberAnimation {
        id: settle
        target: root
        property: "progress"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.curveStandard
    }
}
