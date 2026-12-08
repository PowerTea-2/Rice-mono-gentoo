import QtQuick
import QtQuick.Window
import Quickshell.Hyprland
import qs.core
import qs.services
import qs.panels.bar

// Preview: top bar over a stand-in wallpaper at 1920 px.
Window {
    width: 1920
    height: 140
    visible: true
    color: "#000"

    // Stand-in wallpaper so translucency is visible.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "#2b2e33" }
            GradientStop { position: 0.5; color: "#55504a" }
            GradientStop { position: 1.0; color: "#1c1f24" }
        }
    }

    Component.onCompleted: {
        const mk = (id, windows, urgent) => ({ id, urgent, name: String(id),
            toplevels: { values: new Array(windows) }, activate() { console.log("activate", id); } });
        const ws = [mk(1, 2, false), mk(2, 1, false), mk(3, 3, false), mk(5, 1, false), mk(7, 1, true),
                    { id: -98, urgent: false, name: "special:mono-slate-terminal", toplevels: { values: [1] } }];
        Hyprland.workspaces = { values: ws };
        const mon = Qt.createQmlObject(`import Quickshell.Hyprland; HyprlandMonitor { name: "HDMI-A-1" }`, this);
        mon.activeWorkspace = ws[1];
        Hyprland.monitor = mon;
        Hyprland.activeToplevel = { title: "~/Rice-mono-gentoo — nvim", monitor: mon,
                                    lastIpcObject: { class: "com.mitchellh.ghostty" } };
        SystemStats.gpuDevice = Qt.resolvedUrl("fakegpu").toString().replace("file://", "");
        Caffeine.active = true;
        Keyboard.states = { "/sys/x::capslock/brightness": true };
        bar.monitor = mon;
    }

    // After the services' own file reads (which would reset these).
    Timer {
        interval: 300
        running: true
        onTriggered: {
            Recording.commPath = Qt.resolvedUrl("fakeproc/comm").toString().replace("file://", "");
            Recording.startedAt = Date.now() - 83000;
            Recording.active = true;
        }
    }

    BarContent {
        id: bar
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: Theme.barHeight
        monitor: null
        barWindow: null
    }
}
