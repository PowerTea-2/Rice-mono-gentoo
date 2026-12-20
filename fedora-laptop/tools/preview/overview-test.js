// Unit tests for panels/overview/layout.js (run by check.sh under node). The
// QML `.pragma library` line is stripped and the file evaluated in its own
// scope, as calendar-test.js does.
"use strict";
const fs = require("fs");
const path = require("path");

const src = fs.readFileSync(path.join(__dirname, "../../quickshell/mono-slate/panels/overview/layout.js"), "utf8")
    .replace(/^\.pragma library\s*/, "");
const L = new Function(src + "\nreturn { arrange, mix, neighbour, windowRect };")();

let failed = 0;
function ok(name, cond, detail) {
    if (cond) console.log("  ok    " + name);
    else { failed++; console.log("  FAIL  " + name + (detail !== undefined ? ": " + JSON.stringify(detail) : "")); }
}
const area = { x: 40, y: 140, w: 1566, h: 830 };
const opts = { gap: 24, below: 22, maxScale: 1 };
const inside = (r, a) => r.x >= a.x - 1 && r.y >= a.y - 1 && r.x + r.w <= a.x + a.w + 1 && r.y + r.h <= a.y + a.h + 1;
const overlap = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
const aspect = r => r.w / r.h;

console.log("overview layout");
ok("no windows: nothing", L.arrange([], area, opts).length === 0);

// One maximised window: scaled down to fit, aspect kept, centred.
{
    const [r] = L.arrange([{ x: 8, y: 40, w: 1630, h: 1020 }], area, opts);
    ok("one window: fits the area", inside(r, area), r);
    ok("one window: aspect kept", Math.abs(aspect(r) - 1630 / 1020) < 0.01, r);
    ok("one window: centred", Math.abs(r.x + r.w / 2 - (area.x + area.w / 2)) <= 1, r);
}

// A small window is never blown up.
{
    const [r] = L.arrange([{ x: 600, y: 400, w: 400, h: 300 }], area, opts);
    ok("small window: real size at most", r.w === 400 && r.h === 300, r);
}

// Dwindle: big left, two stacked right. Same scale for all, no overlap,
// left one stays left.
{
    const wins = [{ x: 8, y: 40, w: 811, h: 1032 }, { x: 827, y: 40, w: 811, h: 512 }, { x: 827, y: 560, w: 811, h: 512 }];
    const out = L.arrange(wins, area, opts);
    ok("three windows: all inside", out.every(r => inside(r, area)), out);
    ok("three windows: no overlap", !overlap(out[0], out[1]) && !overlap(out[0], out[2]) && !overlap(out[1], out[2]), out);
    const s = out.map((r, i) => r.w / wins[i].w);
    ok("three windows: one scale", Math.max(...s) - Math.min(...s) < 0.01, s);
    ok("three windows: the left one stays leftmost", out[0].x < out[1].x && out[0].x < out[2].x, out);
}

// Many windows wrap into rows, and rows keep reading order.
{
    const wins = [];
    for (let i = 0; i < 7; i++) wins.push({ x: (i % 4) * 400, y: Math.floor(i / 4) * 500, w: 380, h: 480 });
    const out = L.arrange(wins, area, opts);
    const rows = new Set(out.map(r => r.y + r.h / 2)).size;
    ok("seven windows: more than one row", rows > 1, out);
    ok("seven windows: all inside, no overlap",
       out.every(r => inside(r, area)) && out.every((a, i) => out.every((b, j) => i === j || !overlap(a, b))), out);
    ok("seven windows: first window top-left", out.every(r => out[0].y <= r.y + 1) && out[0].x <= out[1].x, out);
    // Room for the label under each row.
    const sorted = out.slice().sort((a, b) => a.y - b.y);
    const gaps = [];
    for (let i = 1; i < sorted.length; i++) if (sorted[i].y > sorted[i - 1].y + sorted[i - 1].h) gaps.push(sorted[i].y - sorted[i - 1].y - sorted[i - 1].h);
    ok("seven windows: label room between rows", gaps.every(g => g >= opts.gap + opts.below - 1), gaps);
}

// Mix and keys.
{
    const m = L.mix({ x: 0, y: 0, w: 100, h: 50 }, { x: 100, y: 200, w: 50, h: 25 }, 0.5);
    ok("mix halfway", m.x === 50 && m.y === 100 && m.w === 75 && m.h === 37.5, m);
    const grid = [{ x: 0, y: 0, w: 100, h: 100 }, { x: 200, y: 0, w: 100, h: 100 }, { x: 0, y: 200, w: 100, h: 100 }, { x: 200, y: 220, w: 100, h: 100 }];
    ok("right from top-left: top-right", L.neighbour(grid, 0, 1, 0) === 1);
    ok("down from top-left: bottom-left", L.neighbour(grid, 0, 0, 1) === 2);
    ok("left from top-left: none", L.neighbour(grid, 0, -1, 0) === -1);
    ok("up from bottom-right: top-right", L.neighbour(grid, 3, 0, -1) === 1);
}

// Geometry from Hyprland.
{
    const r = L.windowRect({ at: [1928, 40], size: [800, 600] }, 1920, 0);
    ok("window rect: relative to the monitor", r.x === 8 && r.y === 40 && r.w === 800 && r.h === 600, r);
    ok("window rect: unknown geometry", L.windowRect({}, 0, 0) === null);
    ok("window rect: hidden window", L.windowRect({ at: [0, 0], size: [10, 10], hidden: true }, 0, 0) === null);
}

if (failed) { console.log("overview layout: " + failed + " failed"); process.exit(1); }
console.log("overview layout: ok");
