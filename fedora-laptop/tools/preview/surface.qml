import QtQuick
import QtQuick.Window
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.UPower
import qs.core
import qs.services
import qs.panels.surface

// Preview: the island layout at 1920×1080. previewQuery picks the state:
//   (empty) rest · activity · osd · caps · track · peek · popups · center
//   dashboard · launcher · session · fullscreen
//   laptop: brightness · kbd · battery-plug · battery-low · battery-critical · profile
//   <state>-mid: grabbed ~120 ms into the morph instead of settled.
Window {
    id: win

    width: 1920
    height: 1080
    visible: true
    color: "#000"

    readonly property string query: previewQuery
    readonly property bool mid: query.endsWith("-mid")
    readonly property string scene: mid ? query.slice(0, -4) : query

    // Stand-in wallpaper: the laptop default, true black (OLED).
    Rectangle { anchors.fill: parent; color: "#000000" }

    Component { id: notif; Notification {} }
    Component { id: action; NotificationAction {} }

    Component.onCompleted: {
        const mk = (id, windows, urgent) => ({ id, urgent, name: String(id),
            toplevels: { values: new Array(windows) }, activate() {} });
        const ws = [mk(1, 2, false), mk(2, 1, false), mk(3, 3, false), mk(5, 1, false)];
        Hyprland.workspaces = { values: ws };
        const mon = Qt.createQmlObject(`import Quickshell.Hyprland; HyprlandMonitor { name: "eDP-1" }`, this);
        mon.activeWorkspace = ws[1];
        Hyprland.monitor = mon;
        Hyprland.activeToplevel = { title: "~/src/rice-mono-gentoo — nvim", monitor: mon,
                                    lastIpcObject: { class: "com.mitchellh.ghostty" } };
        SystemStats.gpuDevice = Qt.resolvedUrl("fakegpu").toString().replace("file://", "");
        surface.monitor = mon;
        // Resting state: a paused player (no now-playing accessory).
        Mpris.p1.isPlaying = scene === "activity" || scene === "peek" || scene === "track";
        Config.notifications.server = true;
    }

    // After the services' own startup reads (which would reset these), then
    // the state itself: right away for a settled grab, late for a mid-morph.
    Timer {
        interval: 300
        running: true
        onTriggered: {
            // Neutral values in place of the build machine's.
            SystemInfo.distro = "Fedora Linux";
            SystemInfo.hostname = "fedora";
            if (win.scene === "activity") {
                Recording.commPath = Qt.resolvedUrl("fakeproc/comm").toString().replace("file://", "");
                Recording.startedAt = Date.now() - 83000;
                Recording.active = true;
            }
            go.start();
        }
    }
    Timer {
        id: go
        interval: win.mid ? 2080 : 1
        onTriggered: win.apply()
    }

    function apply() {
        IslandState.armed = true;
        // Long enough to still show at the grab.
        Config.osd.timeout = 5000;
        switch (scene) {
        case "osd": IslandState.show("volume"); break;
        case "caps":
            Keyboard.states = { "/sys/x::capslock/brightness": true };
            IslandState.show("caps");
            break;
        case "track": IslandState.show("media"); break;
        case "peek": surface.island.peeking = true; break;
        case "popups":
        case "center": {
            const mk = o => Notifications.add(notif.createObject(win, o));
            mk({ appName: "Thunar", summary: "Copy complete", body: "3 files copied to <b>~/Pictures</b>", appIcon: "thunar" });
            mk({ appName: "Discord", summary: "nyx", body: "are you pushing the island tonight?", appIcon: "",
                 actions: [action.createObject(win, { identifier: "reply", text: "Reply" }),
                           action.createObject(win, { identifier: "mark", text: "Mark read" })] });
            mk({ appName: "Battery Monitor", summary: "Disk almost full", body: "/ has 4% free space remaining.",
                 urgency: NotificationUrgency.Critical, appIcon: "" });
            if (scene === "center") ShellState.overlay = "notifications";
            break;
        }
        case "dashboard": ShellState.showDashboard("overview"); break;
        case "launcher": ShellState.openLauncher("apps"); break;
        case "session": ShellState.openSession(""); break;
        case "fullscreen":
            surface.fullscreen = true;
            IslandState.show("volume");
            break;
        case "brightness":
            Brightness.device = "amdgpu_bl1"; Brightness.max = 255; Brightness.raw = 92;
            Brightness.stepScreen(1);
            break;
        case "kbd":
            Brightness.kbdDevice = "asus::kbd_backlight"; Brightness.kbdMax = 3; Brightness.kbdRaw = 1;
            Brightness.stepKbd(1);
            break;
        case "battery-plug":
            UPower.battery.state = UPowerDeviceState.Charging;
            UPower.battery.timeToFull = 2460;
            UPower.battery.changeRate = 41.2;
            Battery.armed = true;
            UPower.onBattery = false;
            break;
        case "battery-low":
        case "battery-critical":
            UPower.battery.percentage = scene === "battery-low" ? 0.14 : 0.05;
            UPower.battery.timeToEmpty = scene === "battery-low" ? 1680 : 540;
            Battery.armed = true;
            Battery.raise(scene === "battery-low" ? "low" : "critical");
            break;
        case "profile":
            Power.profilesAvailable = true;
            Profiles.settled = true;
            Profiles.toggleSaver();
            break;
        }
    }

    SurfaceContent {
        id: surface
        anchors.fill: parent
        monitor: null
        barWindow: null
    }
}
