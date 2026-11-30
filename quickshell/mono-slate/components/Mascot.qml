import QtQuick
import qs.core
import qs.services

// "Dot": MONO SLATE's dot-matrix mascot (original design).
// An 11×9 grid creature with a red antenna tip.
//   sleep  no media player          eyes shut, z's drift up
//   idle   player present, paused    slow breathing, random blinks
//   dance  playing                   bounces and steps on each detected
//                                    beat (Visualiser.beat); notes float up.
//                                    Without cava, it bobs on a steady tempo.
// Drawn on one Canvas; repaints only when the frame changes.
Item {
    id: root

    property real dot: 4                 // dot size in px
    property real gap: 1.5
    readonly property real pitch: dot + gap

    // Previews can pin a mood; normally it follows the player state.
    property string forceMood: ""
    readonly property string mood: forceMood !== "" ? forceMood
        : !Media.available ? "sleep" : Media.playing ? "dance" : "idle"

    // Reduced motion / animations off: Dot keeps its mood's face but holds
    // still (no bounce, steps, blinks or particles).
    readonly property bool animate: Motion.enabled

    // Animation state.
    property bool blink: false
    property bool stepA: true
    property bool flash: false
    property real bob: 0                 // vertical offset, in dots

    implicitWidth: 11 * pitch + pitch * 4   // room on the right for notes / z's
    implicitHeight: 9 * pitch + pitch * 3   // headroom for the bounce

    // ── Frames ─────────────────────────────────────────────────────────────
    // '#' body, 'A' antenna tip (accent), '.' off.
    readonly property var head: [
        ".....A.....",
        ".....#.....",
        "..#######..",
        ".#.......#.",
    ]
    readonly property var eyesOpen:  [".#.#...#.#.", ".#.#...#.#."]
    readonly property var eyesShut:  [".#.......#.", ".#.##.##.#."]
    readonly property var eyesHappy: [".#.##.##.#.", ".#.......#."]
    readonly property var mouthFlat: ".#...#...#."
    readonly property var mouthSmile: ".#..###..#."
    readonly property var chin: "..#######.."
    readonly property var feetStand: "..#.....#.."
    readonly property var feetA: "..##....#.."
    readonly property var feetB: "..#....##.."

    readonly property var frame: {
        const eyes = mood === "sleep" || (mood === "idle" && blink) ? eyesShut
                   : mood === "dance" ? eyesHappy : eyesOpen;
        const rows = head.concat(eyes, [mood === "dance" ? mouthSmile : mouthFlat, chin,
                                         mood === "dance" ? (stepA ? feetA : feetB) : feetStand]);
        // Arms: alternate raised on each step while dancing.
        if (mood === "dance") {
            const up = stepA ? 4 : 5, down = stepA ? 5 : 4;
            rows[up] = "#" + rows[up].slice(1);
            rows[down] = rows[down].slice(0, 10) + "#";
        }
        return rows;
    }

    onFrameChanged: canvas.requestPaint()
    onFlashChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        x: 0
        y: root.pitch * 2 - root.bob * root.pitch
        width: 11 * root.pitch
        height: 9 * root.pitch
        renderStrategy: Canvas.Cooperative

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const f = root.frame;
            for (let r = 0; r < f.length; r++) {
                for (let c = 0; c < f[r].length; c++) {
                    const ch = f[r][c];
                    if (ch === ".") continue;
                    if (ch === "A") {
                        ctx.fillStyle = root.mood === "sleep" ? Theme.color.textMuted
                                      : root.flash ? Theme.color.text : Theme.color.accent;
                    } else {
                        ctx.fillStyle = root.mood === "sleep" ? Theme.color.textSecondary : Theme.color.text;
                    }
                    ctx.fillRect(c * root.pitch, r * root.pitch, root.dot, root.dot);
                }
            }
        }

        Behavior on y { NumberAnimation { duration: root.mood === "dance" ? 90 : 900; easing.type: Easing.OutQuad } }
    }

    // ── Floating particles: notes while dancing, z's while asleep ──────────
    Repeater {
        id: particles
        model: 3
        delegate: Item {
            id: particle
            required property int index
            property real t: 0                       // 0..1 lifetime
            x: 10 * root.pitch + (index % 2) * root.pitch
            y: root.pitch * (8 - t * 7)
            opacity: t > 0 ? (1 - t) : 0
            width: root.pitch * 2
            height: root.pitch * 2

            // Note: a stem + head; Z: a 3×3 zig-zag. Both in dots.
            Repeater {
                model: root.mood === "sleep"
                       ? [[0, 0], [1, 0], [2, 0], [1, 1], [0, 2], [1, 2], [2, 2]]
                       : [[1, 0], [1, 1], [0, 2], [1, 2]]
                Rectangle {
                    required property var modelData
                    x: modelData[0] * root.pitch * 0.7
                    y: modelData[1] * root.pitch * 0.7
                    width: root.dot * 0.7
                    height: root.dot * 0.7
                    color: root.mood === "sleep" ? Theme.color.textMuted : Theme.color.textSecondary
                }
            }

            NumberAnimation on t {
                id: rise
                running: false
                from: 0; to: 1
                duration: root.mood === "sleep" ? 2600 : 1100
                easing.type: Easing.OutQuad
            }

            function launch() { rise.restart(); }
        }
    }

    // ── Drivers ────────────────────────────────────────────────────────────
    // Beat-driven dance (cava). Each beat: step, flash, bounce, maybe a note.
    property int _particle: 0
    Connections {
        target: Visualiser
        function onBeatChanged() { if (root.mood === "dance") root.step(); }
    }

    function step() {
        if (!animate) return;
        stepA = !stepA;
        flash = true;
        flashOff.restart();
        bob = 1;
        bobDown.restart();
        if (Math.random() < 0.45) {
            const p = particles.itemAt(_particle);
            if (p) p.launch();
            _particle = (_particle + 1) % 3;
        }
    }

    Timer { id: flashOff; interval: 110; onTriggered: root.flash = false }
    Timer { id: bobDown; interval: 110; onTriggered: root.bob = 0 }

    // Fallback tempo when the visualiser isn't running (cava missing/disabled).
    Timer {
        interval: 520
        repeat: true
        running: root.visible && root.animate && root.mood === "dance" && !Visualiser.running
        onTriggered: root.step()
    }

    // Idle: slow breathing and random blinks.
    Timer {
        interval: 1800
        repeat: true
        running: root.visible && root.animate && root.mood === "idle"
        onTriggered: root.bob = root.bob > 0 ? 0 : 0.5
        onRunningChanged: if (!running && root.mood !== "dance") root.bob = 0
    }
    Timer {
        id: blinker
        interval: 2500 + Math.random() * 3500
        repeat: true
        running: root.visible && root.animate && root.mood === "idle"
        onTriggered: {
            root.blink = true;
            unblink.restart();
            interval = 2500 + Math.random() * 3500;
        }
    }
    Timer { id: unblink; interval: 140; onTriggered: root.blink = false }

    // Sleep: a z every few seconds.
    Timer {
        interval: 1700
        repeat: true
        running: root.visible && root.animate && root.mood === "sleep"
        triggeredOnStart: true
        onTriggered: {
            const p = particles.itemAt(root._particle);
            if (p) p.launch();
            root._particle = (root._particle + 1) % 3;
        }
    }
}
