import QtQuick
import QtQuick.Window
import Quickshell.Hyprland
import qs.core
import qs.services
import qs.panels.overview

// Logic check for the overview (panels/overview): how far it's open while
// four fingers move and after they lift, which windows it shows and where,
// keys and clicks turned into Hyprland dispatches (Lua and classic), and
// a window dropped on a workspace.
Window {
    id: win

    width: 1646
    height: 1029
    visible: true

    readonly property var gestures: Gestures

    function expect(cond, what) { if (!cond) throw new Error("overview_check: " + what); }
    function near(a, b) { return Math.abs(a - b) < 1e-6; }
    function gesture(name, phase, value) {
        Hyprland.rawEvent({ name: "custom", data: "mono-slate:gesture:" + name + ":" + phase + ":" + Number(value).toFixed(3) });
    }
    function last() { return Hyprland.dispatched[Hyprland.dispatched.length - 1]; }
    function find(item, test) {
        for (const c of item.children) {
            if (test(c)) return c;
            const r = find(c, test);
            if (r) return r;
        }
        return null;
    }

    OverviewMotion { id: motion }

    Component { id: monitorType; HyprlandMonitor {} }
    Component { id: workspaceType; HyprlandWorkspace {} }
    Component { id: toplevelType; HyprlandToplevel {} }
    Component { id: contentType; OverviewContent { width: 1646; height: 1029 } }

    property var content: null
    property int closes: 0
    property int refreshesBefore: 0
    property var dropped: null

    function toplevel(address, cls, at, size, extra) {
        return toplevelType.createObject(win, { address, title: cls,
            lastIpcObject: Object.assign({ class: cls, at, size, mapped: true, hidden: false }, extra || {}) });
    }

    property int step: 0
    readonly property var steps: [
        { wait: 300, run: () => {
            Config.animation.enabled = false;
            ShellState.closeOverlay();
            expect(motion.progress === 0 && !motion.shown, "starts closed");

            // ── Four fingers up from the desktop: follows, then commits ────
            win.gesture("overview", "begin", 0);
            expect(motion.tracking && motion.shown && motion.progress === 0, "begin: tracking, shown");
            win.gesture("overview", "progress", 0.4);
            expect(near(motion.progress, 0.4), "follows the fingers: " + motion.progress);
            win.gesture("overview", "cancel", 0.1);
            expect(motion.progress === 0 && !motion.shown && ShellState.overlay === "", "cancel: back to the desktop");

            win.gesture("overview", "begin", 0);
            win.gesture("overview", "progress", 0.6);
            win.gesture("overview", "commit", 0.6);
            expect(ShellState.overlay === "overview" && motion.progress === 1 && !motion.tracking, "commit: open");

            // ── Four fingers down from the overview: follows, then closes ──
            win.gesture("dashboard", "begin", 0);
            win.gesture("dashboard", "progress", 0.25);
            expect(motion.tracking && near(motion.progress, 0.75), "closing follows the fingers: " + motion.progress);
            win.gesture("dashboard", "cancel", 0.25);
            expect(ShellState.overlay === "overview" && motion.progress === 1, "cancel: stays open");
            win.gesture("dashboard", "begin", 0);
            win.gesture("dashboard", "progress", 0.5);
            win.gesture("dashboard", "commit", 0.5);
            expect(ShellState.overlay === "" && motion.progress === 0 && !motion.shown, "down closes it (not the dashboard)");

            // Up with a panel open closes the panel; the overview stays put.
            ShellState.overlay = "dashboard";
            win.gesture("overview", "begin", 0);
            win.gesture("overview", "progress", 0.5);
            expect(!motion.tracking && motion.progress === 0, "up over a panel doesn't move the overview");
            win.gesture("overview", "commit", 0.5);
            expect(ShellState.overlay === "", "up closes the panel");

            // Super+O (IPC toggle).
            ShellState.toggleOverlay("overview");
            expect(motion.progress === 1, "toggle opens");
            ShellState.toggleOverlay("overview");
            expect(motion.progress === 0, "toggle closes");

            // ── Animated: carries on from where the fingers lifted ─────────
            Config.animation.enabled = true;
            win.gesture("overview", "begin", 0);
            win.gesture("overview", "progress", 0.5);
            win.gesture("overview", "commit", 0.5);
            expect(ShellState.overlay === "overview" && near(motion.progress, 0.5),
                   "commit animates on from 0.5, no jump: " + motion.progress);
        } },
        { wait: 700, run: () => {
            expect(motion.progress === 1, "settles open: " + motion.progress);
            ShellState.closeOverlay();
            expect(motion.progress === 1 && motion.shown, "closing animates");
        } },
        { wait: 600, run: () => {
            expect(motion.progress === 0 && !motion.shown, "settles closed: " + motion.progress);
            Config.animation.enabled = false;

            // ── Content: the windows of the workspace on screen ────────────
            const mon = monitorType.createObject(win, { name: "eDP-1", x: 1920, y: 0 });
            const other = monitorType.createObject(win, { name: "HDMI-A-1", x: 0, y: 0 });
            const ws = (id, m) => workspaceType.createObject(win, { id, monitor: m });
            const one = ws(1, mon), two = ws(2, mon), three = ws(3, mon), four = ws(4, other), special = ws(-98, mon);
            // Hyprland's positions include the monitor's offset (1920).
            const left = win.toplevel("a10", "com.mitchellh.ghostty", [1928, 40], [815, 981]);
            const right = win.toplevel("b20", "firefox", [2751, 40], [807, 981]);
            const floating = win.toplevel("c30", "org.pulseaudio.pavucontrol", [2400, 300], [560, 420]);
            const hidden = win.toplevel("d40", "firefox", [2751, 40], [807, 981], { hidden: true });
            const unmapped = win.toplevel("e50", "foot", [0, 0], [0, 0]);
            const noGeometry = toplevelType.createObject(win, { address: "f60", lastIpcObject: {} });
            two.toplevels = { values: [left, right, floating, hidden, unmapped, noGeometry] };
            Hyprland.workspaces = { values: [three, four, special, two, one] };
            mon.activeWorkspace = two;
            Hyprland.activeToplevel = right;
            Hyprland.usingLua = true;

            win.content = contentType.createObject(win, { monitor: mon });
            const c = win.content;
            c.closeRequested.connect(() => win.closes++);
            c.focusPanel();

            expect(c.toplevels.length === 3 && c.toplevels.indexOf(hidden) < 0 && c.toplevels.indexOf(unmapped) < 0,
                   "shows mapped, visible windows only: " + c.toplevels.length);
            expect(c.real[0].x === 8 && c.real[0].y === 40, "positions are relative to the monitor: " + JSON.stringify(c.real[0]));
            expect(c.workspaces.map(w => w.id).join() === "1,2,3", "strip: this monitor's workspaces in order: "
                   + c.workspaces.map(w => w.id).join());

            // Thumbnails: inside the area, apart, all at one scale.
            const a = c.gridArea, g = c.grid;
            const scale = g[0].w / c.real[0].w;
            for (let i = 0; i < g.length; i++) {
                expect(g[i].x >= a.x - 1 && g[i].y >= a.y - 1 && g[i].x + g[i].w <= a.x + a.w + 1
                       && g[i].y + g[i].h <= a.y + a.h + 1, "thumbnail " + i + " inside the area");
                expect(Math.abs(g[i].w / c.real[i].w - scale) < 0.01, "thumbnail " + i + " at the common scale");
                for (let j = 0; j < i; j++)
                    expect(g[i].x >= g[j].x + g[j].w || g[j].x >= g[i].x + g[i].w
                           || g[i].y >= g[j].y + g[j].h || g[j].y >= g[i].y + g[i].h, "thumbnails " + j + " and " + i + " overlap");
            }
            expect(c.selected === 1, "the focused window starts selected: " + c.selected);

            // ── Keys ────────────────────────────────────────────────────────
            const before = g.reduce((m, r, i) => r.x < g[m].x ? i : m, 0);
            c.selected = before;
            expect(c.handleKey(Qt.Key_Right) && g[c.selected].x > g[before].x, "→ selects the window to the right");
            const moved = c.selected;
            c.handleKey(Qt.Key_Left);
            expect(g[c.selected].x < g[moved].x, "← back to the left");
            const start = c.selected;
            for (let i = 0; i < 3; i++) c.handleKey(Qt.Key_Tab);
            expect(c.selected === start, "Tab cycles through all three");
            c.handleKey(Qt.Key_Backtab);
            expect(c.selected === (start + 2) % 3, "Shift+Tab goes back");
            expect(!c.handleKey(Qt.Key_A), "unbound keys pass through");

            c.selected = c.toplevels.indexOf(right);
            c.handleKey(Qt.Key_Return);
            expect(win.last() === 'hl.dsp.focus({ window = "address:0xb20" })' && win.closes === 1 && c.raised === "b20",
                   "Enter focuses the window and closes: " + win.last());
            c.handleKey(Qt.Key_Delete);
            expect(win.last() === 'hl.dsp.window.close({ window = "address:0xb20" })', "Delete closes it: " + win.last());
            c.handleKey(Qt.Key_3);
            expect(win.last() === 'hl.dsp.focus({ workspace = "3" })', "3 shows workspace 3: " + win.last());
            c.handleKey(Qt.Key_0);
            expect(win.last() === 'hl.dsp.focus({ workspace = "10" })', "0 shows workspace 10: " + win.last());
            const n1 = Hyprland.dispatched.length;
            c.handleKey(Qt.Key_2);
            expect(Hyprland.dispatched.length === n1 && win.closes === 2, "the workspace on screen closes instead");
            c.handleKey(Qt.Key_Escape);
            expect(win.closes === 3 && Hyprland.dispatched.length === n1, "Esc closes");

            // ── Strip: drop targets ────────────────────────────────────────
            const t3 = c.tileCenter("3"), tNew = c.tileCenter("emptym");
            expect(c.tileAt(t3.x, t3.y) === "3", "tile 3 under its centre");
            expect(c.tileAt(tNew.x, tNew.y) === "emptym", "the new tile is the first empty workspace");
            expect(c.tileAt(t3.x, c.height - 10) === "", "nothing under the grid");

            c.showWorkspace("emptym");
            expect(win.last() === 'hl.dsp.focus({ workspace = "emptym" })', "new: " + win.last());

            // ── Classic config: the same as dispatchers ────────────────────
            Hyprland.usingLua = false;
            c.activate(c.toplevels.indexOf(left));
            expect(win.last() === "focuswindow address:0xa10", "classic focus: " + win.last());
            c.closeWindow("a10");
            expect(win.last() === "closewindow address:0xa10", "classic close: " + win.last());
            c.moveWindow("a10", "3");
            expect(win.last() === "movetoworkspacesilent 3,address:0xa10", "classic move: " + win.last());
            c.showWorkspace("3");
            expect(win.last() === "workspace 3", "classic workspace: " + win.last());
            Hyprland.usingLua = true;

            // Nothing malformed reaches Hyprland.
            const n2 = Hyprland.dispatched.length;
            WindowControl.closeWindow("0xa10");
            WindowControl.focusWindow("a10 ; exec x");
            WindowControl.moveWindow("a10", "3; exec x");
            WindowControl.showWorkspace("special:x");
            WindowControl.showWorkspace("");
            expect(Hyprland.dispatched.length === n2, "malformed addresses and workspaces are dropped");

            // Not interactive (opening or closing): keys do nothing.
            c.interactive = false;
            expect(!c.handleKey(Qt.Key_Return) && Hyprland.dispatched.length === n2, "keys wait until fully open");
            c.interactive = true;

            // Window events refresh positions; others don't.
            win.refreshesBefore = Hyprland.toplevelRefreshes;
            Hyprland.rawEvent({ name: "activewindowv2", data: "b20" });
            Hyprland.rawEvent({ name: "openwindow", data: "f70,2,foot,foot" });
            Hyprland.rawEvent({ name: "closewindow", data: "f70" });

            // ── Drag a window onto workspace 3 ─────────────────────────────
            const item = win.find(c, o => o.address === "c30" && o.drop !== undefined);
            expect(item !== null, "a delegate per window");
            win.dropped = item;
            item.drop("3");
            expect(item.leaving, "dropping");
        } },
        { wait: 300, run: () => {
            expect(Hyprland.toplevelRefreshes === win.refreshesBefore + 1,
                   "one refresh after a burst of window events: " + (Hyprland.toplevelRefreshes - win.refreshesBefore));
            const moves = Hyprland.dispatched.filter(d => d === 'hl.dsp.window.move({ window = "address:0xc30", workspace = "3", follow = false })');
            expect(moves.length === 1, "the dropped window moves to 3, silently: " + win.last());
        } },
        { wait: 1500, run: () => {
            // Hyprland (the mock) didn't move it: it comes back.
            expect(!win.dropped.leaving && win.dropped.opacity === 1 && win.dropped.dragX === 0, "a refused move puts it back");
            console.log("overview_check: ok");
        } },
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
