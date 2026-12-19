import QtQuick
import QtQuick.Window
import qs.core
import qs.services
import qs.panels.surface

// Logic check for the OLED look and burn-in guard: the true-black palette,
// the pixel-shift orbit (bounds, single steps, a closed loop), the bar's
// contents and the resting island following it, and the idle dim.
Window {
    id: win

    width: 1920
    height: 1080
    visible: true

    function expect(cond, what) { if (!cond) throw new Error("burnin_check: " + what); }
    function same(a, b) { return Qt.colorEqual(a, b); }

    SurfaceContent {
        id: surface
        anchors.fill: parent
        monitor: null
        barWindow: null
        screenName: "eDP-1"
    }

    readonly property var island: surface.island
    readonly property var bar: surface.barContent
    property real baseX: 0
    property real baseY: 0

    property int step: 0
    readonly property var steps: [
        { wait: 400, run: () => {
            Config.animation.enabled = false;

            // ── Palette ──────────────────────────────────────────────────
            expect(Config.appearance.palette === "oled" && Theme.oled, "OLED palette by default");
            expect(same(Theme.color.background, "#000000") && same(Theme.color.surface, "#000000"),
                   "true black background and panels");
            expect(Theme.barBackground.a === 1 && same(Theme.barBackground, "#000000"), "the bar is opaque black");
            expect(!Config.appearance.blur, "no blur by default");
            expect(Theme.color.text.r < 1, "text stops short of white");
            Config.appearance.palette = "slate";
            expect(!Theme.oled && same(Theme.color.background, "#101010"), "slate palette on request");
            Config.appearance.palette = "oled";

            // ── Orbit ────────────────────────────────────────────────────
            const o = BurnIn.orbit;
            expect(o.length === 15, "15 points: " + o.length);
            const seen = {};
            for (let i = 0; i < o.length; i++) {
                const p = o[i], q = o[(i + 1) % o.length];
                expect(Math.abs(p[0]) <= 2 && Math.abs(p[1]) <= 1, "point " + i + " inside ±2 × ±1: " + p);
                expect(!seen[p], "point " + i + " once: " + p);
                seen[p] = true;
                const step = Math.max(Math.abs(p[0] - q[0]), Math.abs(p[1] - q[1]));
                expect(step === 1, "one pixel from point " + i + " to the next: " + p + " → " + q);
            }
            expect(o[0][0] === 0 && o[0][1] === 0, "starts in place");

            // ── Shift ────────────────────────────────────────────────────
            expect(BurnIn.step === 0 && BurnIn.dx === 0 && BurnIn.dy === 0, "no offset at first");
            win.baseX = island.x;
            win.baseY = island.y;
            expect(bar.x === 0 && bar.y === surface.barTop, "bar contents in place");
            BurnIn.advance();
            expect(BurnIn.dx === 1 && BurnIn.dy === -1, "next point: " + BurnIn.dx + "," + BurnIn.dy);
            expect(island.x === win.baseX + 1 && island.y === win.baseY - 1, "the island follows: " + island.x + "," + island.y);
            expect(bar.x === 1 && bar.y === surface.barTop - 1, "the bar's contents follow: " + bar.x + "," + bar.y);
            expect(bar.leftShown && bar.rightShown, "at rest the sides stay: " + bar.centerLeft + " vs " + bar.restLeft);
            expect(Math.abs(bar.centerLeft - bar.restLeft) < 1 && Math.abs(bar.centerRight - bar.restRight) < 1,
                   "island edges in the bar's own coordinates: " + bar.centerLeft + "–" + bar.centerRight
                   + " vs " + bar.restLeft + "–" + bar.restRight);
            for (let i = 1; i < o.length; i++) BurnIn.advance();
            expect(BurnIn.step === 0 && island.x === win.baseX, "a full loop comes back");
            BurnIn.advance();
            Config.oled.pixelShift = false;
            expect(BurnIn.dx === 0 && BurnIn.dy === 0 && island.x === win.baseX, "pixel shift off: in place");
            Config.oled.pixelShift = true;
            expect(BurnIn.dx === 1, "pixel shift on again");
            BurnIn.step = 0;

            // ── Idle dim ─────────────────────────────────────────────────
            expect(!BurnIn.dimmed && BurnIn.level === 1, "not dimmed with input");
            expect(BurnIn.monitor.timeout === 45 && !BurnIn.monitor.respectInhibitors,
                   "idle after 45 s of no input, video or not");
            BurnIn.monitor.isIdle = true;
            expect(BurnIn.dimmed && Math.abs(BurnIn.level - 0.35) < 0.001, "dims when idle: " + BurnIn.level);
        } },
        { wait: 120, run: () => {
            expect(Math.abs(surface.staticLevel - 0.35) < 0.001, "static contents dimmed: " + surface.staticLevel);
            expect(Math.abs(bar.opacity - 0.35) < 0.001, "bar contents dimmed: " + bar.opacity);
            expect(Math.abs(island.restLevel - 0.35) < 0.001, "resting island dimmed");
            IslandState.armed = true;
            expect(IslandState.show("volume") && island.view === "osd", "a level still shows while idle");
            IslandState.clear();
            BurnIn.monitor.isIdle = false;
        } },
        { wait: 120, run: () => {
            expect(surface.staticLevel === 1 && bar.opacity === 1 && island.restLevel === 1, "input brings them back");
            Config.oled.idleDimSeconds = 0;
            BurnIn.monitor.isIdle = true;
            expect(!BurnIn.monitor.enabled && !BurnIn.dimmed && BurnIn.level === 1, "dim off at 0 s");
            BurnIn.monitor.isIdle = false;
            Config.oled.idleDimSeconds = 45;
            Config.oled.idleDimOpacity = 0.02;
            BurnIn.monitor.isIdle = true;
            expect(BurnIn.level === 0.1, "never dimmer than 0.1: " + BurnIn.level);
            BurnIn.monitor.isIdle = false;
            Config.oled.idleDimOpacity = 0.35;
            console.log("burnin_check: ok");
        } }
    ]

    Timer {
        id: runner
        interval: win.steps[0].wait
        running: true
        onTriggered: {
            win.steps[win.step].run();
            win.step++;
            if (win.step < win.steps.length) {
                interval = win.steps[win.step].wait;
                restart();
            }
        }
    }
}
