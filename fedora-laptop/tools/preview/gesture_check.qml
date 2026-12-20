import QtQuick
import QtQuick.Window
import Quickshell.Hyprland
import qs.core
import qs.services

// Logic check for services/Gestures.qml: the events gestures.lua posts on
// Hyprland's socket (custom>>mono-slate:gesture:<name>:<phase>:<value>)
// drive the progress properties and open or close the right panels.
Window {
    id: win

    width: 200
    height: 120
    visible: true

    // Created up front, as shell.qml does, so it hears the first event.
    readonly property var gestures: Gestures

    function expect(cond, what) { if (!cond) throw new Error("gesture_check: " + what); }
    function send(name, data) { Hyprland.rawEvent({ name: name, data: data }); }
    function gesture(name, phase, value) {
        send("custom", "mono-slate:gesture:" + name + ":" + phase + ":" + Number(value).toFixed(3));
    }

    property int step: 0
    readonly property var steps: [
        { wait: 300, run: () => {
            Config.animation.enabled = false;
            ShellState.closeOverlay();

            // ── Progress follows the fingers ───────────────────────────────
            win.gesture("dashboard", "begin", 0);
            expect(Gestures.active === "dashboard" && Gestures.progress === 0, "begin: " + Gestures.active);
            win.gesture("dashboard", "progress", 0.42);
            expect(Math.abs(Gestures.progress - 0.42) < 1e-6, "progress 0.42: " + Gestures.progress);
            win.gesture("launcher", "progress", 0.9);
            expect(Math.abs(Gestures.progress - 0.42) < 1e-6, "another gesture's progress is ignored");
            win.gesture("dashboard", "progress", 1.7);
            expect(Gestures.progress === 1, "progress clamps to 1");

            // ── Cancel: back where it started ──────────────────────────────
            win.gesture("dashboard", "cancel", 0.2);
            expect(Gestures.active === "" && Gestures.progress === 0, "cancel resets");
            expect(ShellState.overlay === "", "cancel opens nothing: " + ShellState.overlay);

            // ── Four fingers down: dashboard ───────────────────────────────
            win.gesture("dashboard", "begin", 0);
            win.gesture("dashboard", "commit", 0.6);
            expect(Gestures.active === "" && ShellState.overlay === "dashboard", "down opens the dashboard");
            win.gesture("dashboard", "commit", 0.6);
            expect(ShellState.overlay === "dashboard", "down again keeps it open");

            // ── Four fingers up: closes the open panel, else the overview ──
            win.gesture("overview", "commit", 0.5);
            expect(ShellState.overlay === "", "up closes the dashboard: " + ShellState.overlay);
            win.gesture("overview", "commit", 0.5);
            expect(ShellState.overlay === "overview", "up with nothing open opens the overview: " + ShellState.overlay);
            win.gesture("overview", "commit", 0.5);
            expect(ShellState.overlay === "", "up again closes it");
            ShellState.overlay = "settings";
            win.gesture("overview", "commit", 0.5);
            expect(ShellState.overlay === "", "up closes settings too");

            // ── Pinch: launcher, and pinch again closes it ─────────────────
            ShellState.launcherMode = "clipboard";
            win.gesture("launcher", "begin", 0);
            win.gesture("launcher", "commit", 0.5);
            expect(ShellState.overlay === "launcher" && ShellState.launcherMode === "apps", "pinch opens the app launcher");
            win.gesture("launcher", "commit", 0.5);
            expect(ShellState.overlay === "", "pinch again closes it");

            // Down from the launcher swaps to the dashboard.
            ShellState.openLauncher("apps");
            win.gesture("dashboard", "commit", 0.5);
            expect(ShellState.overlay === "dashboard", "down from the launcher: " + ShellState.overlay);
            ShellState.closeOverlay();

            // Down closes the overview (Mission Control).
            ShellState.overlay = "overview";
            win.gesture("dashboard", "commit", 0.5);
            expect(ShellState.overlay === "", "down closes the overview");

            // ── Other traffic on the socket is ignored ─────────────────────
            win.send("custom", "something-else:launcher:commit:1");
            win.send("workspace", "mono-slate:gesture:launcher:commit:1.000");
            win.send("custom", "mono-slate:gesture:launcher");
            win.send("custom", "mono-slate:gesture:launcher:jump:1.000");
            win.send("custom", "mono-slate:gesture:sideways:commit:1.000");
            expect(ShellState.overlay === "" && Gestures.active === "", "unrelated and malformed events change nothing");

            console.log("gesture_check: ok");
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
