pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core

// Touchpad gestures that drive the shell. dotfiles/hypr/mono_slate/gestures.lua
// reports each one on Hyprland's event socket as it happens:
//   custom>>mono-slate:gesture:<name>:<phase>:<value>
// phase: begin, progress (value 0-1), commit or cancel.
//
//   overview    four fingers up: closes the open panel; with none open,
//               the overview (panels/overview), which follows the fingers
//   dashboard   four fingers down: closes the overview (following the
//               fingers), else opens the dashboard
//   launcher    four fingers pinch: opens the launcher, or closes it
Singleton {
    id: root

    // The gesture in flight ("" when none) and how far it has gone (0-1),
    // for panels that follow the fingers.
    property string active: ""
    property real progress: 0

    readonly property string prefix: "mono-slate:gesture:"

    function handle(name: string, phase: string, value: real) {
        switch (phase) {
        case "begin":
            active = name;
            progress = 0;
            return;
        case "progress":
            if (active === name) progress = Math.max(0, Math.min(1, value));
            return;
        case "commit":
            active = "";
            progress = 0;
            commit(name);
            return;
        case "cancel":
            active = "";
            progress = 0;
            return;
        }
        console.warn("[mono-slate] gestures: unknown phase", phase);
    }

    function commit(name: string) {
        switch (name) {
        case "overview":
            if (ShellState.overlay !== "") ShellState.closeOverlay();
            else ShellState.overlay = "overview";
            return;
        case "dashboard":
            if (ShellState.overlay === "overview") ShellState.closeOverlay();
            else if (!ShellState.dashboardOpen) ShellState.overlay = "dashboard";
            return;
        case "launcher":
            ShellState.openLauncher("apps");
            return;
        }
        console.warn("[mono-slate] gestures: unknown gesture", name);
    }

    // "mono-slate:gesture:dashboard:commit:0.420" → handle("dashboard", "commit", 0.42)
    function parse(data: string) {
        const parts = data.slice(prefix.length).split(":");
        if (parts.length !== 3) {
            console.warn("[mono-slate] gestures: malformed event", data);
            return;
        }
        handle(parts[0], parts[1], parseFloat(parts[2]) || 0);
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "custom" && event.data.startsWith(root.prefix)) root.parse(event.data);
        }
    }
}
