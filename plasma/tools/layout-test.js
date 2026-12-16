#!/usr/bin/env node
// Runs plasma/panel/layout.js against a stand-in for Plasma's desktop
// scripting API (plasma-workspace shell/scripting) in several starting
// layouts, and checks the result. Then the global theme's default layout
// (look-and-feel/org.monoslate.desktop/contents/layouts/), which Plasma runs
// on an empty desktop.
//
//   node plasma/tools/layout-test.js
"use strict";
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const SCRIPT = fs.readFileSync(path.join(__dirname, "../panel/layout.js"), "utf8")
    .replaceAll("@ICON@", "/home/u/.local/share/icons/hicolor/scalable/apps/mono-slate-launcher.svg");
const LNF_SCRIPT = fs.readFileSync(path.join(__dirname,
    "../look-and-feel/org.monoslate.desktop/contents/layouts/org.kde.plasma.desktop-layout.js"), "utf8");

function run(start, { immutability = "mutable", script = SCRIPT, extra = {} } = {}) {
    const state = { panels: [], immutability, out: "", nextId: 1 };

    class Widget {
        constructor(type, panel, opts = {}) {
            this.type = type;
            this.panel = panel;
            this.id = state.nextId++;
            this.config = {};
            this.currentConfigGroup = [];
            this.globalShortcut = opts.globalShortcut || "";
        }
        writeConfig(k, v) {
            this.config[this.currentConfigGroup.join("/") + "/" + k] = v;
        }
        remove() {
            if (state.immutability !== "mutable") return; // Applet::destroy is a no-op when locked
            this.panel._widgets = this.panel._widgets.filter(w => w !== this);
        }
    }

    class Panel {
        constructor(opts = {}) {
            if (state.immutability !== "mutable" && !opts.initial) throw new Error("locked");
            Object.assign(this, { location: "floating", screen: 0, height: 44, floating: true,
                lengthMode: "fill", alignment: "left", hiding: "none", opacity: "adaptive" }, opts);
            delete this.initial;
            this._widgets = [];
            this.removed = false;
            state.panels.push(this);
        }
        widgets(type) {
            return this._widgets.filter(w => !type || w.type === type);
        }
        addWidget(type) {
            const w = new Widget(type, this);
            if (state.immutability === "mutable") this._widgets.push(w);
            return w;
        }
        remove() {
            if (state.immutability !== "mutable") return;
            this.removed = true;
            // Plasma deletes it later; panels() lists it until then.
        }
    }

    for (const p of start) {
        const panel = new Panel({ initial: true, ...p.props });
        for (const w of p.widgets) {
            const [type, shortcut] = Array.isArray(w) ? w : [w];
            panel._widgets.push(new Widget(type, panel, { globalShortcut: shortcut }));
        }
    }

    const sandbox = {
        Panel,
        panels: () => state.panels.slice(),
        print: s => { state.out += s; },
        immutability: () => state.immutability,
        setImmutability: v => { state.immutability = v; },
        ...extra,
    };
    vm.runInNewContext(script, sandbox);
    const live = state.panels.filter(p => !p.removed);
    return { live, out: state.out, immutability: state.immutability };
}

let failures = 0;
function check(cond, what) {
    console.log((cond ? "  ok    " : "  FAIL  ") + what);
    if (!cond) failures++;
}

const BAR = ["org.kde.plasma.kickoff", "org.monoslate.dots", "org.monoslate.windowtitle",
    "org.kde.plasma.panelspacer", "org.monoslate.clock", "org.kde.plasma.panelspacer",
    "org.monoslate.stats", "org.kde.plasma.systemtray"];
const types = p => p.widgets().map(w => w.type);
const DEFAULT = [{ props: { location: "bottom", floating: true },
    widgets: [["org.kde.plasma.kickoff", "Alt+F1"], "org.kde.plasma.pager", "org.kde.plasma.icontasks",
        "org.kde.plasma.marginsseparator", "org.kde.plasma.systemtray", "org.kde.plasma.digitalclock",
        "org.kde.plasma.showdesktop"] }];

console.log("default Plasma layout");
let r = run(DEFAULT);
const top = r.live.find(p => p.location === "top");
const bottom = r.live.find(p => p.location === "bottom");
check(r.live.length === 2, "two panels");
check(top && JSON.stringify(types(top)) === JSON.stringify(BAR), "top bar widgets in order");
check(top.height === 32 && top.floating === false && top.lengthMode === "fill" && top.opacity === "translucent",
    "bar: 32 px, not floating, full width, translucent");
const kickoff = top.widgets("org.kde.plasma.kickoff")[0];
check(kickoff.config["General/icon"].endsWith("mono-slate-launcher.svg"), "launcher icon set");
check(kickoff.globalShortcut === "Alt+F1", "launcher keeps Alt+F1");
check(JSON.stringify(types(bottom)) === JSON.stringify(["org.kde.plasma.icontasks"]), "dock keeps only the task manager");
check(bottom.floating && bottom.lengthMode === "fit" && bottom.alignment === "center" && bottom.hiding === "dodgewindows",
    "dock: floating, fit, centred, dodge windows");
check(!r.out.includes("error"), "no error printed");

console.log("custom launcher shortcut");
r = run([{ props: { location: "bottom" }, widgets: [["org.kde.plasma.kickoff", "Meta+Space"], "org.kde.plasma.taskmanager"] }]);
check(r.live.find(p => p.location === "top").widgets("org.kde.plasma.kickoff")[0].globalShortcut === "Meta+Space",
    "shortcut carried over");
check(JSON.stringify(types(r.live.find(p => p.location === "bottom"))) === JSON.stringify(["org.kde.plasma.taskmanager"]),
    "full task manager kept as it is");

console.log("re-run over an earlier MONO SLATE bar");
r = run([
    { props: { location: "top", height: 32 }, widgets: [["org.kde.plasma.kickoff", "Alt+F1"], ...BAR.slice(1)] },
    { props: { location: "bottom", lengthMode: "fit" }, widgets: ["org.kde.plasma.icontasks"] },
]);
check(r.live.length === 2 && r.live.filter(p => p.location === "top").length === 1, "old bar replaced, not doubled");
check(r.live.find(p => p.location === "top").widgets("org.kde.plasma.kickoff")[0].globalShortcut === "Alt+F1",
    "shortcut kept across re-runs");

console.log("no bottom panel");
r = run([]);
const dock = r.live.find(p => p.location === "bottom");
check(dock && JSON.stringify(types(dock)) === JSON.stringify(["org.kde.plasma.icontasks"]), "dock created with icon tasks");

console.log("bottom panel without a task manager");
r = run([{ props: { location: "bottom" }, widgets: ["org.kde.plasma.digitalclock"] }]);
check(JSON.stringify(types(r.live.find(p => p.location === "bottom"))) === JSON.stringify(["org.kde.plasma.icontasks"]),
    "icon tasks added");

console.log("someone else's top panel");
const before = [{ props: { location: "top" }, widgets: ["org.kde.plasma.appmenu"] }, ...DEFAULT];
r = run(before);
check(r.out.startsWith("error:"), "refuses with an error");
check(r.live.length === 2 && types(r.live[1]).length === 7, "and changes nothing");

console.log("top panel on another screen");
r = run([{ props: { location: "top", screen: 1 }, widgets: ["org.kde.plasma.appmenu"] }, ...DEFAULT]);
check(!r.out.includes("error") && r.live.length === 3, "left alone; bar added on screen 0");

console.log("widgets locked");
r = run(DEFAULT, { immutability: "userImmutable" });
check(r.live.length === 2 && JSON.stringify(types(r.live.find(p => p.location === "top"))) === JSON.stringify(BAR),
    "unlocks for the change");
check(r.immutability === "userImmutable", "and locks again");

// ── Global theme default layout ─────────────────────────────────────────
const HOME = "/home/u";
function runLnf({ widgets, files = [] }) {
    const desktops = [0, 1].map(screen => ({
        screen, wallpaperPlugin: "", currentConfigGroup: [], config: {},
        writeConfig(k, v) { this.config[this.currentConfigGroup.join("/") + "/" + k] = v; },
    }));
    const stock = ["org.kde.plasma.kickoff", "org.kde.plasma.pager", "org.kde.plasma.icontasks",
        "org.kde.plasma.panelspacer", "org.kde.plasma.digitalclock", "org.kde.plasma.systemtray"];
    const extra = {
        currentActivity: () => "activity-1",
        desktopsForActivity: id => (id === "activity-1" ? desktops : []),
        // Real userDataPath: one argument picks a standard directory, two
        // join a path to the generic data (or named) location.
        userDataPath: (type, p) => (p === undefined
            ? { pictures: HOME + "/Pictures" }[type] || HOME
            : HOME + "/.local/share/" + p),
        fileExists: f => files.includes(f),
    };
    // knownWidgetTypes is a getter on the global object in Plasma.
    Object.defineProperty(extra, "knownWidgetTypes", { get: () => [...stock, ...widgets], enumerable: true });
    const r = run([], { script: LNF_SCRIPT, extra });
    return { ...r, desktops };
}
const MONO = ["org.monoslate.dots", "org.monoslate.windowtitle", "org.monoslate.clock", "org.monoslate.stats"];
const ICON_FILE = HOME + "/.local/share/icons/hicolor/scalable/apps/mono-slate-launcher.svg";
const WALL = HOME + "/Pictures/nothing-dots.png";

console.log("global theme layout, MONO SLATE widgets installed");
r = runLnf({ widgets: MONO, files: [ICON_FILE, WALL] });
let lt = r.live.find(p => p.location === "top");
let lb = r.live.find(p => p.location === "bottom");
check(r.live.length === 2, "two panels");
check(lt && JSON.stringify(types(lt)) === JSON.stringify(BAR), "top bar widgets in order (same as panel.sh)");
check(lt.height === 32 && lt.floating === false && lt.lengthMode === "fill" && lt.hiding === "none"
    && lt.opacity === "translucent", "bar: 32 px, not floating, full width, always shown, translucent");
check(lt.widgets("org.kde.plasma.kickoff")[0].config["General/icon"] === ICON_FILE, "launcher icon set");
check(lb && JSON.stringify(types(lb)) === JSON.stringify(["org.kde.plasma.icontasks"]), "dock: icon task manager");
check(lb.floating && lb.lengthMode === "fit" && lb.alignment === "center" && lb.hiding === "dodgewindows"
    && lb.opacity === "translucent", "dock: floating, fit, centred, dodge windows, translucent");
check(r.desktops.every(d => d.wallpaperPlugin === "org.kde.image"), "desktops: picture wallpaper");
check(r.desktops.every(d => d.config["Wallpaper/org.kde.image/General/Image"] === "file://" + WALL),
    "desktops: the lock screen's dots wallpaper");

console.log("global theme layout, stock Plasma only");
r = runLnf({ widgets: [] });
lt = r.live.find(p => p.location === "top");
check(JSON.stringify(types(lt)) === JSON.stringify(["org.kde.plasma.kickoff", "org.kde.plasma.pager",
    "org.kde.plasma.panelspacer", "org.kde.plasma.digitalclock", "org.kde.plasma.panelspacer",
    "org.kde.plasma.systemtray"]), "bar falls back to the pager and digital clock");
check(!("General/icon" in lt.widgets("org.kde.plasma.kickoff")[0].config), "launcher keeps its own icon");
check(r.desktops.every(d => d.wallpaperPlugin === "org.kde.image" && Object.keys(d.config).length === 0),
    "desktops: Plasma's default picture");
check(!r.out.includes("error"), "no error printed");

if (failures) {
    console.log(`${failures} failed`);
    process.exit(1);
}
console.log("all passed");
