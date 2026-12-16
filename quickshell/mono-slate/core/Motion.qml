pragma Singleton

import QtQuick
import Quickshell

// Animation tokens. Durations are scaled by the configured speed and collapse
// to 0 when animations are disabled or reduced motion is on, so bindings stay
// valid and nothing waits on a transition.
Singleton {
    id: root

    readonly property bool enabled: Config.animation.enabled && !Config.animation.reducedMotion
    readonly property real speed: Math.max(0.25, Math.min(3.0, Config.animation.speed))

    function d(ms) { return enabled ? Math.round(ms * speed) : 0; }

    readonly property int hover: d(120)
    readonly property int press: d(110)
    readonly property int small: d(200)
    readonly property int launcher: d(250)
    readonly property int panel: d(320)
    readonly property int expand: d(220)
    readonly property int dismiss: d(180)
    readonly property int layout: d(240)
    // Delay between consecutive items in a staggered entrance.
    readonly property int stagger: d(28)
    // Press feedback: scale while held.
    readonly property real pressScale: enabled ? 0.96 : 1

    // Shape morphs (the island, the notification drawer) run on a spring:
    // ~160 ms to 90 %, a ~4 % overshoot, settled in about half a second.
    // Its timing follows the speed setting like the durations above (spring
    // by 1 / speed², damping by 1 / speed: time scales with speed).
    readonly property real _springSpeed: Math.max(0.5, speed)
    readonly property real spring: 4.0 / (_springSpeed * _springSpeed)
    readonly property real springDamping: 0.33 / _springSpeed
    // Shrinking uses a firmer spring: no undershoot below the resting size.
    readonly property real springDampingFirm: 0.44 / _springSpeed

    // Material "emphasized" style curves without overshoot.
    // Entrances decelerate, exits accelerate, state changes are standard.
    readonly property list<real> curveEnter: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
    readonly property list<real> curveExit: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0]
    readonly property list<real> curveStandard: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]
}
