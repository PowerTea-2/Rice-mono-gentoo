.pragma library

// Window overview layout (panels/overview). Plain functions on plain
// objects, so tools/preview/overview-test.js can test them under node.

function cx(r) { return r.x + r.w / 2; }
function cy(r) { return r.y + r.h / 2; }

// Mission Control: every window keeps its size relative to the others (one
// scale for all of them), in rows that follow where the windows are now
// (top to bottom, then left to right), as large as fits `area` but never
// larger than `maxScale`. Rows are centred, and so is the whole block.
//
//   wins  [{ x, y, w, h }]  where the windows are now
//   area  { x, y, w, h }    room for the thumbnails
//   opts  { gap, below, maxScale }
//         gap    space between thumbnails and between rows
//         below  room under each row (the window's label)
//   returns [{ x, y, w, h }], one per window, in the order of `wins`
function arrange(wins, area, opts) {
    const n = wins.length;
    if (n === 0 || area.w <= 0 || area.h <= 0) return [];
    const gap = opts && opts.gap !== undefined ? opts.gap : 24;
    const below = opts && opts.below !== undefined ? opts.below : 0;
    const maxScale = opts && opts.maxScale !== undefined ? opts.maxScale : 1;

    const size = wins.map(r => ({ w: Math.max(1, r.w), h: Math.max(1, r.h) }));
    const byRow = wins.map((r, i) => i).sort((a, b) => cy(wins[a]) - cy(wins[b]) || cx(wins[a]) - cx(wins[b]) || a - b);

    let best = null;
    for (let rows = 1; rows <= n; rows++) {
        const cols = Math.ceil(n / rows);
        // Fewer windows than this many rows can fill: tried already.
        if ((rows - 1) * cols >= n) continue;
        const lines = [];
        for (let r = 0; r < rows; r++)
            lines.push(byRow.slice(r * cols, (r + 1) * cols)
                .sort((a, b) => cx(wins[a]) - cx(wins[b]) || cy(wins[a]) - cy(wins[b]) || a - b));

        let s = maxScale;
        let tall = 0;
        for (const line of lines) {
            const wide = line.reduce((t, i) => t + size[i].w, 0);
            s = Math.min(s, (area.w - gap * (line.length - 1)) / wide);
            tall += Math.max(...line.map(i => size[i].h));
        }
        s = Math.min(s, (area.h - gap * (lines.length - 1) - below * lines.length) / tall);
        if (best === null || s > best.s + 1e-9) best = { s, lines };
    }

    const s = Math.max(best.s, 0.02);
    const heights = best.lines.map(line => Math.max(...line.map(i => size[i].h)) * s);
    const total = heights.reduce((t, h) => t + h, 0) + below * best.lines.length + gap * (best.lines.length - 1);
    const out = new Array(n);
    let y = area.y + (area.h - total) / 2;
    best.lines.forEach((line, r) => {
        const wide = line.reduce((t, i) => t + size[i].w * s, 0) + gap * (line.length - 1);
        let x = area.x + (area.w - wide) / 2;
        for (const i of line) {
            const w = size[i].w * s, h = size[i].h * s;
            out[i] = { x: Math.round(x), y: Math.round(y + (heights[r] - h) / 2), w: Math.round(w), h: Math.round(h) };
            x += w + gap;
        }
        y += heights[r] + below + gap;
    });
    return out;
}

// From `a` (t = 0) to `b` (t = 1).
function mix(a, b, t) {
    return {
        x: a.x + (b.x - a.x) * t,
        y: a.y + (b.y - a.y) * t,
        w: a.w + (b.w - a.w) * t,
        h: a.h + (b.h - a.h) * t,
    };
}

// The rect in `rects` (index into it) nearest to `from` in direction
// (dx, dy) — one of (±1, 0), (0, ±1) — for arrow keys; -1 if none lies
// that way. Distance across the direction counts double, so moving right
// stays in the row when it can.
function neighbour(rects, from, dx, dy) {
    const a = rects[from];
    if (!a) return -1;
    let best = -1, bestCost = Infinity;
    rects.forEach((b, i) => {
        if (i === from || !b) return;
        const along = (cx(b) - cx(a)) * dx + (cy(b) - cy(a)) * dy;
        if (along <= 1) return;
        const across = Math.abs((cx(b) - cx(a)) * dy) + Math.abs((cy(b) - cy(a)) * dx);
        const cost = along + 2 * across;
        if (cost < bestCost) { bestCost = cost; best = i; }
    });
    return best;
}

// Where a window is now, in the overview's coordinates: Hyprland's
// `clients` geometry (layout pixels) minus the monitor's position. null
// when Hyprland hasn't reported it (or the window isn't shown).
function windowRect(ipc, monitorX, monitorY) {
    if (!ipc || !ipc.at || !ipc.size || ipc.hidden === true || ipc.mapped === false) return null;
    const w = ipc.size[0], h = ipc.size[1];
    if (!(w > 0 && h > 0)) return null;
    return { x: ipc.at[0] - monitorX, y: ipc.at[1] - monitorY, w, h };
}
