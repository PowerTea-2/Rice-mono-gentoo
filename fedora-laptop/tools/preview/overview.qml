import QtQuick
import QtQuick.Window
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.core
import qs.panels.overview

// Preview: the overview (Mission Control) at the laptop panel's layout size
// (2880 × 1800 at 1.75). Four windows on workspace 2, one of them floating.
//   ""        fully open, the focused window selected
//   mid       45 % into the four-finger swipe, over the desktop it leaves
//   drag      a window dragged onto workspace 3
//   empty     a workspace with no windows
//   classic   no workspace strip (Settings → Overview)
Window {
    id: win

    width: 1646
    height: 1029
    visible: true
    color: "#000"

    readonly property string query: previewQuery

    Component { id: monitorType; HyprlandMonitor {} }
    Component { id: workspaceType; HyprlandWorkspace {} }
    Component { id: toplevelType; HyprlandToplevel {} }

    property var desktop: []

    function toplevel(address, cls, title, at, size, extra) {
        return toplevelType.createObject(win, {
            address, title,
            lastIpcObject: Object.assign({ address: "0x" + address, class: cls, title, at, size,
                                           mapped: true, hidden: false, floating: false }, extra || {}),
            wayland: { appId: cls },
        });
    }

    Component.onCompleted: {
        const mon = monitorType.createObject(win, { name: "eDP-1" });
        const ws = id => workspaceType.createObject(win, { id, monitor: mon });
        const one = ws(1), two = ws(2), three = ws(3), five = ws(5), six = ws(6);

        // Tiled with 8 px gaps under the 32 px bar.
        const shell = toplevel("5f1a20", "com.mitchellh.ghostty", "user@fedora: ~/src", [8, 40], [815, 981]);
        const web = toplevel("5f1b40", "firefox", "New Tab — Mozilla Firefox", [831, 40], [807, 486]);
        const files = toplevel("5f1c60", "org.gnome.Nautilus", "Home", [831, 534], [807, 487]);
        const mixer = toplevel("5f1d80", "org.pulseaudio.pavucontrol", "Volume Control", [520, 300], [560, 420],
                               { floating: true });
        // Not shown: a tab hidden in a group, and a window still mapping.
        const grouped = toplevel("5f1e00", "firefox", "Hidden tab", [831, 40], [807, 486], { hidden: true });
        const unmapped = toplevel("5f1e20", "foot", "Starting", [0, 0], [0, 0]);
        two.toplevels = { values: [shell, web, files, mixer, grouped, unmapped] };
        win.desktop = [shell, web, files, mixer];

        one.toplevels = { values: [
            toplevel("5f2000", "com.mitchellh.ghostty", "btop", [8, 40], [815, 981]),
            toplevel("5f2020", "com.mitchellh.ghostty", "nvim", [831, 40], [807, 981]) ] };
        three.toplevels = { values: [toplevel("5f3000", "org.gnome.Loupe", "wallpaper.png", [8, 40], [1630, 981])] };
        five.toplevels = { values: [
            toplevel("5f5000", "Spotify", "Spotify", [8, 40], [1100, 981]),
            toplevel("5f5020", "org.gnome.Calculator", "Calculator", [1116, 40], [522, 981]) ] };

        Hyprland.workspaces = { values: [five, two, one, three, six] };
        mon.activeWorkspace = query === "empty" ? six : two;
        Hyprland.monitor = mon;
        Hyprland.activeToplevel = web;
        Config.overview.workspaces = query !== "classic";

        content.monitor = mon;
        content.progress = query === "mid" ? 0.45 : 1;
        content.interactive = query !== "mid";
        content.focusPanel();
        if (query === "drag") dragTimer.start();
    }

    // The desktop under the overview: the windows where they are.
    Repeater {
        model: win.query === "mid" ? win.desktop : []
        delegate: ScreencopyView {
            required property var modelData
            x: modelData.lastIpcObject.at[0]
            y: modelData.lastIpcObject.at[1]
            width: modelData.lastIpcObject.size[0]
            height: modelData.lastIpcObject.size[1]
            captureSource: modelData.wayland
        }
    }

    OverviewContent {
        id: content
        anchors.fill: parent
        onCloseRequested: console.log("[preview] close requested")
    }

    // The files window, picked up and held over workspace 3.
    Timer {
        id: dragTimer
        interval: 300
        onTriggered: {
            const item = win.find(content, o => o.address === "5f1c60" && o.dragging !== undefined);
            const tile = content.tileCenter("3");
            // Picked up near the top middle, pointer now on the tile.
            item.grab = Qt.point(item.width / 2, 24);
            item.dragging = true;
            item.dragX = tile.x - (item.rect.x + item.grab.x);
            item.dragY = tile.y + 10 - (item.rect.y + item.grab.y);
            content.dropHover = content.tileAt(tile.x, tile.y + 10);
        }
    }

    function find(item, test) {
        for (const c of item.children) {
            if (test(c)) return c;
            const r = find(c, test);
            if (r) return r;
        }
        return null;
    }
}
