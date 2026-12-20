import QtQuick
import QtQuick.Window
import qs.core
import qs.services
import qs.panels.desktop

// Logic check for the wallpaper: the picker's rows (black, yours, the
// bundled ones), choosing one, and the view: the new picture fades in over
// the old one, which is let go; a picture that can't load keeps the one
// shown; black fades everything out; the dim. Ends on a bundled one.
Window {
    id: win

    width: 960
    height: 600
    visible: true
    color: "#000000"

    function expect(cond, what) { if (!cond) throw new Error("wallpaper_check: " + what); }
    // Qt's own line for the picture that can't load, on purpose (render.py).
    readonly property var expectedWarnings: ["Cannot open: file://" + dir + "/missing.png"]

    readonly property string dir: Qt.resolvedUrl("fakewalls").toString().replace("file://", "")
    readonly property string ours: Qt.resolvedUrl("../../dotfiles/wallpapers").toString().replace("file://", "")

    WallpaperView {
        id: view
        anchors.fill: parent
    }
    readonly property var a: view.slotA
    readonly property var b: view.slotB

    property int step: 0
    readonly property var steps: [
        { wait: 300, run: () => {
            Config.animation.enabled = true;

            // ── Rows ─────────────────────────────────────────────────────
            const rows = Wallpapers.parse("/p/sea.webp\n/p/My Pic.JPG\n--\n/r/dot-grid.png\n");
            expect(rows.length === 4, "black, two of yours, one bundled: " + rows.length);
            expect(rows[0].path === "" && rows[0].name === "Black", "black first");
            expect(rows[1].name === "My Pic" && rows[1].detail === "JPG" && rows[1].path === "/p/My Pic.JPG", "yours named by file, in name order");
            expect(rows[3].name === "dot-grid" && rows[3].detail === "MONO SLATE", "bundled ones marked");
            expect(Wallpapers.parse("--\n").length === 1, "no pictures: black alone");
            Wallpapers.entries = rows;
            expect(Wallpapers.search("black")[0].path === "", "black found by name");
            expect(Wallpapers.search("sea").length === 1, "search by name");
            expect(Wallpapers.folder === Wallpapers.home + "/Pictures/Wallpapers", "default folder: " + Wallpapers.folder);
            Config.wallpaper.folder = "~/Art";
            expect(Wallpapers.folder === Wallpapers.home + "/Art", "your folder, ~ expanded");
            Config.wallpaper.folder = "";
            expect(Wallpapers.bundled.endsWith("/dotfiles/wallpapers"), "bundled beside the shell");

            // ── Choosing ─────────────────────────────────────────────────
            expect(Wallpapers.current === "" && !view.showing, "black to start, nothing drawn");
            Wallpapers.apply(rows[1]);
            expect(Config.wallpaper.path === "/p/My Pic.JPG" && Wallpapers.current === "/p/My Pic.JPG", "choosing saves it");
            Wallpapers.apply(rows[0]);
            expect(Config.wallpaper.path === "" && view.front === -1, "choosing black clears it");

            Config.wallpaper.path = win.dir + "/ember.png";
            expect(view.showing && view.waiting === 0, "first picture loading into slot A");
        } },
        { wait: 1000, run: () => {
            expect(view.front === 0 && win.a.status === Image.Ready, "first picture shown");
            expect(win.a.opacity === 1, "faded in: " + win.a.opacity);
            expect(win.a.sourceSize.width === win.width && win.a.sourceSize.height === win.height,
                   "decoded at the view's size: " + win.a.sourceSize);
            Config.wallpaper.path = win.dir + "/ink.png";
        } },
        { wait: 250, run: () => {
            expect(view.front === 1 && view.prev === 0, "second picture in slot B, over A");
            expect(win.b.opacity > 0 && win.b.opacity < 1, "fading in: " + win.b.opacity);
            expect(win.a.opacity === 1, "the old one stays under it: " + win.a.opacity);
            expect(win.b.z > win.a.z, "the new one on top");
        } },
        { wait: 1200, run: () => {
            expect(win.b.opacity === 1 && win.a.opacity === 0, "swapped: " + win.b.opacity + " / " + win.a.opacity);
            expect(win.a.source.toString() === "", "the old picture let go");
            Config.wallpaper.dim = 0.5;
            expect(view.dim === 0.5, "dim");
            Config.wallpaper.dim = 2;
            expect(view.dim === 0.8, "dim at most 0.8");
            Config.wallpaper.dim = 0;
            Config.wallpaper.path = win.dir + "/missing.png";
        } },
        { wait: 600, run: () => {
            expect(view.front === 1 && view.waiting === -1 && win.b.opacity === 1, "a missing file keeps the one shown");
            expect(win.a.source.toString() === "", "and nothing kept for it");
            Config.wallpaper.path = "";
        } },
        { wait: 1000, run: () => {
            expect(view.front === -1 && win.a.opacity === 0 && win.b.opacity === 0, "black: faded out");
            expect(!view.showing, "nothing to draw");
            expect(win.b.source.toString() === "", "picture let go");
            Config.wallpaper.path = win.ours + "/dot-ring.png";
        } },
        { wait: 1000, run: () => {
            expect(view.front >= 0 && view.frontOpacity === 1, "a bundled one shown");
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
