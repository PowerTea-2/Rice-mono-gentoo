import QtQuick
import QtQuick.Window
import Quickshell.Services.Notifications
import qs.core
import qs.services
import qs.panels.surface

// Logic check for the island layout: what the island shows and when
// (priorities, holds, panels, peeking, fullscreen), fullscreen detection,
// the notification drawer, the bar outline (the island joining it below the
// strip, the clamps), the bar's sides making way, and the spring itself
// (sampled frame by frame: it arrives, overshoots a little when growing and
// never undershoots the pill when collapsing).
Window {
    id: win

    width: 1920
    height: 1080
    visible: true

    function expect(cond, what) { if (!cond) throw new Error("island_check: " + what); }

    Component { id: notif; Notification {} }

    SurfaceContent {
        id: surface
        anchors.fill: parent
        monitor: null
        barWindow: null
        screenName: "HDMI-A-1"
    }

    readonly property var island: surface.island
    readonly property var drawer: surface.notificationDrawer
    readonly property var shape: surface.barShape
    readonly property var bar: surface.barContent
    property int notificationWidth: 0

    // The outline's island part matches the island.
    function joined(what) {
        expect(shape.islandOut && surface.islandJoin === 1, what + ": joins the bar's outline");
        expect(Math.abs(shape.ix0 - island.x) < 0.01 && Math.abs(shape.ix1 - island.x - island.width) < 0.01
               && Math.abs(shape.ib - island.y - island.height) < 0.01,
               what + ": the outline follows the island: " + shape.ix0 + "–" + shape.ix1 + " down to " + shape.ib);
        expect(shape.fi > 0 && shape.ci > 0 && shape.fi + shape.ci <= shape.ib - shape.yb + 0.01,
               what + ": fillets and corners fit: " + shape.fi + "/" + shape.ci);
    }

    // Steps run in order, `wait` ms apart (animations need real frames).
    property int step: 0
    property var samples: []
    readonly property var steps: [
        { wait: 400, run: () => {
            Config.animation.enabled = false;
            Config.osd.timeout = 4000;
            Config.notifications.server = true;
            ShellState.overlay = "";

            // ── Fullscreen detection ─────────────────────────────────────
            const ws = (has, tops) => ({ activeWorkspace: { hasFullscreen: has, toplevels: { values: tops } } });
            expect(!IslandState.fullscreenOn(null), "no monitor: not fullscreen");
            expect(!IslandState.fullscreenOn({ activeWorkspace: null }), "no workspace: not fullscreen");
            expect(!IslandState.fullscreenOn(ws(false, [{ wayland: { fullscreen: true } }])), "Hyprland says no: not fullscreen");
            expect(IslandState.fullscreenOn(ws(true, [])), "no toplevel info: trust Hyprland");
            expect(IslandState.fullscreenOn(ws(true, [{ wayland: null }])), "toplevels without Wayland info: trust Hyprland");
            expect(!IslandState.fullscreenOn(ws(true, [{ wayland: { fullscreen: false } }])), "a maximised window is not fullscreen");
            expect(IslandState.fullscreenOn(ws(true, [{ wayland: { fullscreen: false } }, { wayland: { fullscreen: true } }])),
                   "a fullscreen window among others");

            // ── Layout switch ────────────────────────────────────────────
            expect(Config.bar.style === "island" && ShellState.islandMode, "island layout by default");
            Config.bar.style = "classic";
            expect(!ShellState.islandMode, "classic layout on request");
            Config.bar.style = "island";

            // ── Rest ─────────────────────────────────────────────────────
            expect(island.view === "compact", "rests on the clock: " + island.view);
            expect(Math.abs(island.width - island.restWidth) < 0.5 && Math.abs(island.height - island.restHeight) < 0.5,
                   "rest size " + island.width + "×" + island.height);
            expect(island.restHeight < Theme.barHeight, "the pill fits in the bar");
            expect(!surface.modal && !surface.active, "nothing modal or active at rest");
            expect(surface.islandJoin === 0 && !shape.islandOut, "at rest the pill sits inside the bar, on its own");

            // ── Transient levels ─────────────────────────────────────────
            IslandState.armed = false;
            expect(!IslandState.show("volume") && IslandState.kind === "", "ignored before armed");
            IslandState.armed = true;
            const serial = IslandState.serial;
            expect(IslandState.show("volume") && IslandState.kind === "volume" && IslandState.serial === serial + 1, "volume shows");
            expect(island.view === "osd" && island.width === 300 && island.height === 44, "island becomes the level: " + island.view);
            expect(surface.active, "a level keeps the surface mapped");
            win.joined("level");
            island.peeking = true;
            expect(island.view === "osd", "a level outranks the peek");
            island.peeking = false;

            // Hold while pointed at, release restarts the timeout.
            IslandState.held = true;
            expect(!IslandState.holdRunning, "held: no timeout");
            IslandState.held = false;
            expect(IslandState.holdRunning, "released: timeout restarts");

            // A panel takes the island and drops the level.
            ShellState.showDashboard("overview");
            expect(island.view === "dashboard" && IslandState.kind === "", "dashboard replaces the level");
            expect(surface.modal && surface.hostsOverlay, "a panel is modal");
            win.joined("dashboard");
            expect(bar.leftShown && bar.rightShown, "on a wide screen the bar's sides stay");
            expect(!IslandState.show("caps"), "levels are ignored while a panel is open");
            ShellState.overlay = "settings";
            expect(!surface.hostsOverlay && island.view === "compact", "settings is its own window");
            ShellState.closeOverlay();

            // Panels only on their screen.
            ShellState.overlay = "launcher";
            ShellState.overlayScreen = "DP-2";
            expect(!surface.hostsOverlay && island.view === "compact", "another screen's launcher stays there");
            ShellState.overlayScreen = "HDMI-A-1";
            expect(surface.hostsOverlay && island.view === "launcher", "this screen's launcher");
            ShellState.closeOverlay();
            ShellState.overlayScreen = "";

            // Track change: its own, wider face.
            expect(IslandState.show("media") && island.view === "track" && island.width === 360, "track change");
            win.joined("track");
            IslandState.clear();
            expect(surface.islandJoin === 0 && !shape.islandOut, "back at rest: a pill again");

            // ── Peek ─────────────────────────────────────────────────────
            expect(Media.available, "mock player present");
            island.peeking = true;
            expect(island.view === "peek" && island.width === 400, "hover peek shows the player");
            win.joined("peek");
            Config.bar.islandPeek = false;
            expect(island.view === "compact" && !island.peeking, "peek off in settings");
            Config.bar.islandPeek = true;

            // ── Fullscreen ───────────────────────────────────────────────
            surface.fullscreen = true;
            expect(island.hidden && !surface.active, "over fullscreen the resting pill hides and the surface can unmap");
            IslandState.show("volume");
            expect(!island.hidden && surface.active, "a level still shows over fullscreen");
            IslandState.clear();
        } },
        { wait: 120, run: () => {
            expect(surface.barVisibleHeight === 0, "the bar steps aside over fullscreen: " + surface.barVisibleHeight);
            expect(!shape.islandOut, "the hidden pill leaves the outline alone");
            IslandState.show("volume");
        } },
        { wait: 120, run: () => {
            expect(shape.yb === 0, "no strip over fullscreen: " + shape.yb);
            win.joined("level over fullscreen");
            IslandState.clear();
            surface.fullscreen = false;
        } },
        { wait: 120, run: () => {
            expect(surface.barVisibleHeight === Theme.barHeight, "the bar returns");
            expect(!island.hidden && !shape.islandOut, "and the pill with it");

            // ── Drawer ───────────────────────────────────────────────────
            expect(drawer.height === 0 && surface.drawerRect.height === 0, "drawer closed without popups");
            IslandState.popupScreen = "DP-2";
            Notifications.add(notif.createObject(win, { appName: "Test", summary: "elsewhere" }));
            IslandState.popupScreen = "DP-2";
        } },
        { wait: 120, run: () => {
            expect(drawer.height === 0, "another screen's popups stay there");
            IslandState.popupScreen = "HDMI-A-1";
        } },
        { wait: 120, run: () => {
            expect(drawer.height > 40 && surface.active, "popups open the drawer: " + drawer.height);
            expect(surface.drawerRect.x === win.width - drawer.width && surface.drawerRect.y === Theme.barHeight,
                   "drawer hangs from the bar's right end");
            expect(shape.r > 0 && shape.f > 0, "drawer corners rounded");
            ShellState.openLauncher("apps");
        } },
        { wait: 120, run: () => {
            expect(drawer.height > 40 && island.view === "launcher", "popups stay out next to the launcher");
            expect(surface.islandClear, "the launcher clears the drawer");
            win.joined("launcher next to the drawer");
            win.notificationWidth = Config.notifications.width;
            Config.notifications.width = 1100;
        } },
        { wait: 120, run: () => {
            expect(!surface.islandClear && surface.islandJoin === 0 && !shape.islandOut,
                   "the island stays a pill on top of a drawer it would run into");
            Config.notifications.width = win.notificationWidth;
            ShellState.closeOverlay();
            ShellState.overlay = "notifications";
        } },
        { wait: 160, run: () => {
            expect(drawer.hostsCenter && Notifications.unread === 0, "the center opens in the drawer and marks read");
            expect(Notifications.popups.length === 0, "opening the center hides the popups");
            ShellState.closeOverlay();
            Notifications.clearAll();
        } },
        { wait: 120, run: () => {
            expect(drawer.height === 0, "drawer closes when empty");
            shape.drawerHeight = 4;
            expect(shape.f <= 2 && shape.r <= 2 && shape.f >= 0 && shape.r >= 0, "short drawer: curves shrink " + shape.f + "/" + shape.r);
            shape.drawerHeight = Qt.binding(() => drawer.height);

            // ── Spring, sampled ──────────────────────────────────────────
            Config.animation.enabled = true;
            Config.animation.speed = 1;
            win.samples = [];
            ShellState.showDashboard("overview");
            sampler.start();
        } },
        { wait: 900, run: () => {
            const s = win.samples, t = island.target;
            expect(s.length > 20, "sampled frames: " + s.length);
            const h0 = island.restHeight;
            expect(s[0].h < t.height * 0.5, "starts small: " + s[0].h);
            const maxH = Math.max(...s.map(x => x.h));
            expect(maxH > t.height + 1, "overshoots a little when growing: " + maxH + " vs " + t.height);
            expect(maxH < t.height + (t.height - h0) * 0.07, "but not much: " + maxH);
            expect(Math.abs(s[s.length - 1].h - t.height) < 1 && Math.abs(island.width - t.width) < 1,
                   "arrives: " + s[s.length - 1].h + " → " + t.height);
            expect(s.some(x => x.a > 0 && x.a < 1), "contents fade in while it arrives");
            win.samples = [];
            ShellState.closeOverlay();
        } },
        { wait: 900, run: () => {
            sampler.stop();
            const s = win.samples;
            const minH = Math.min(...s.map(x => x.h));
            expect(minH > island.restHeight - 1.5, "collapsing never undershoots the pill: " + minH);
            expect(Math.abs(island.height - island.restHeight) < 1 && island.view === "compact", "back at rest");
            expect(s.some(x => x.j > 0 && x.j < 1), "the pill fades as it joins the bar, and back");

            // ── Narrow screen ────────────────────────────────────────────
            Config.animation.enabled = false;
            win.width = 760;
            ShellState.openSession("");
        } },
        { wait: 120, run: () => {
            expect(!bar.leftShown && !bar.rightShown, "a panel wider than the gap fades the bar's sides: " + surface.islandLeft);
            ShellState.closeOverlay();
        } },
        { wait: 120, run: () => {
            expect(bar.leftShown && bar.rightShown, "and they come back: " + bar.centerLeft + "–" + bar.centerRight);
            win.width = 1920;
            console.log("island_check: ok");
        } }
    ]

    Timer {
        id: sampler
        interval: 16
        repeat: true
        onTriggered: win.samples.push({ h: win.island.height, w: win.island.width, a: win.island.arrival, j: win.island.join })
    }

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
