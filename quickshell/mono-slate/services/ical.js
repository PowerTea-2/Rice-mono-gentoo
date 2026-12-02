.pragma library

// Minimal iCalendar (RFC 5545) reader for the local .ics files that
// vdirsyncer/khal keep: VEVENT summary, location, start/end (DATE or
// DATE-TIME), DURATION, RRULE (DAILY/WEEKLY/MONTHLY/YEARLY with INTERVAL,
// COUNT, UNTIL, BYDAY incl. ordinals, BYMONTHDAY, BYMONTH), EXDATE,
// RECURRENCE-ID overrides and cancelled events.
// Times with a TZID are read as local wall time (the usual case for a
// personal calendar); UTC ("Z") times are converted.

const DAY = 86400000;
const WEEKDAYS = { SU: 0, MO: 1, TU: 2, WE: 3, TH: 4, FR: 5, SA: 6 };

function unfold(text) {
    return text.replace(/\r\n?/g, "\n").replace(/\n[ \t]/g, "");
}

function unescapeText(v) {
    return v.replace(/\\n/gi, " ").replace(/\\([,;\\])/g, "$1").trim();
}

function parseDate(value) {
    const m = value.trim().match(/^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$/);
    if (!m) return null;
    if (m[4] === undefined)
        return { t: new Date(+m[1], +m[2] - 1, +m[3]).getTime(), allDay: true };
    if (m[7])
        return { t: Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +(m[6] || 0)), allDay: false };
    return { t: new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +(m[6] || 0)).getTime(), allDay: false };
}

// "P1D", "PT1H30M", "-PT15M", "P2W"
function parseDuration(value) {
    const m = value.trim().match(/^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$/);
    if (!m) return 0;
    const ms = ((+(m[2] || 0) * 7 + +(m[3] || 0)) * 24 * 3600 + +(m[4] || 0) * 3600 + +(m[5] || 0) * 60 + +(m[6] || 0)) * 1000;
    return m[1] === "-" ? -ms : ms;
}

function parseRule(value) {
    const r = { freq: "", interval: 1, count: 0, until: Infinity, byday: [], bymonthday: [], bymonth: [], wkst: 1 };
    for (const part of value.split(";")) {
        const eq = part.indexOf("=");
        const k = part.slice(0, eq).toUpperCase(), v = part.slice(eq + 1);
        if (k === "FREQ") r.freq = v.toUpperCase();
        else if (k === "INTERVAL") r.interval = Math.max(1, parseInt(v) || 1);
        else if (k === "COUNT") r.count = parseInt(v) || 0;
        else if (k === "UNTIL") { const d = parseDate(v); if (d) r.until = d.allDay ? d.t + DAY - 1 : d.t; }
        else if (k === "WKST") r.wkst = WEEKDAYS[v.toUpperCase()] ?? 1;
        else if (k === "BYDAY") {
            for (const b of v.split(",")) {
                const m = b.trim().toUpperCase().match(/^([+-]?\d+)?(SU|MO|TU|WE|TH|FR|SA)$/);
                if (m) r.byday.push({ n: parseInt(m[1] || "0"), wd: WEEKDAYS[m[2]] });
            }
        }
        else if (k === "BYMONTHDAY") r.bymonthday = v.split(",").map(x => parseInt(x)).filter(x => x);
        else if (k === "BYMONTH") r.bymonth = v.split(",").map(x => parseInt(x) - 1).filter(x => x >= 0);
    }
    return ["DAILY", "WEEKLY", "MONTHLY", "YEARLY"].indexOf(r.freq) >= 0 ? r : null;
}

// Parses concatenated .ics files. A line "X-MONO-FILE:<path>" (inserted by
// the reader before each file) names the calendar for what follows.
function parse(text, baseDir) {
    const events = [];
    let ev = null, nested = 0, calendar = "";
    for (const line of unfold(text).split("\n")) {
        if (line.startsWith("X-MONO-FILE:")) {
            const rel = line.slice(12).slice(baseDir.length).replace(/^\/+/, "");
            calendar = rel.indexOf("/") > 0 ? rel.slice(0, rel.indexOf("/")) : "";
            continue;
        }
        if (line === "BEGIN:VEVENT") { ev = { summary: "", location: "", exdates: [], calendar }; nested = 0; continue; }
        if (!ev) continue;
        if (line === "END:VEVENT") {
            if (ev.start !== undefined && !ev.cancelled) {
                if (ev.end === undefined)
                    ev.end = ev.duration !== undefined ? ev.start + ev.duration : ev.start + (ev.allDay ? DAY : 0);
                delete ev.duration;
                events.push(ev);
            } else if (ev.cancelled && ev.recurrenceId !== undefined) {
                events.push(ev);    // still needed to exclude the master's instance
            }
            ev = null;
            continue;
        }
        if (line.startsWith("BEGIN:")) { nested++; continue; }      // VALARM etc.
        if (line.startsWith("END:")) { nested--; continue; }
        if (nested > 0) continue;

        const colon = line.indexOf(":");
        if (colon < 0) continue;
        const head = line.slice(0, colon), value = line.slice(colon + 1);
        const semi = head.indexOf(";");
        const name = (semi < 0 ? head : head.slice(0, semi)).toUpperCase();
        let d;
        switch (name) {
        case "UID": ev.uid = value.trim(); break;
        case "SUMMARY": ev.summary = unescapeText(value); break;
        case "LOCATION": ev.location = unescapeText(value); break;
        case "STATUS": ev.cancelled = value.trim().toUpperCase() === "CANCELLED"; break;
        case "DTSTART": if ((d = parseDate(value))) { ev.start = d.t; ev.allDay = d.allDay; } break;
        case "DTEND": if ((d = parseDate(value))) ev.end = d.t; break;
        case "DURATION": ev.duration = parseDuration(value); break;
        case "RRULE": ev.rrule = parseRule(value); break;
        case "RECURRENCE-ID": if ((d = parseDate(value))) ev.recurrenceId = d.t; break;
        case "EXDATE":
            for (const v of value.split(",")) if ((d = parseDate(v))) ev.exdates.push(d.t);
            break;
        }
    }

    // Overridden instances replace the master's occurrence on that date.
    const masters = {};
    for (const e of events) if (e.rrule && e.uid && e.recurrenceId === undefined) masters[e.uid] = e;
    const out = [];
    for (const e of events) {
        if (e.recurrenceId !== undefined) {
            const m = masters[e.uid];
            if (m) m.exdates.push(e.recurrenceId);
            if (e.cancelled) continue;
            delete e.rrule;
        }
        out.push(e);
    }
    return out;
}

function daysIn(y, m) { return new Date(y, m + 1, 0).getDate(); }

// Day of month of the n-th `wd` in month m (n < 0 counts from the end),
// or all of them for n === 0.
function nthWeekday(y, m, n, wd) {
    const last = daysIn(y, m);
    const firstMatch = 1 + (wd - new Date(y, m, 1).getDay() + 7) % 7;
    if (n === 0) { const out = []; for (let d = firstMatch; d <= last; d += 7) out.push(d); return out; }
    const d = n > 0 ? firstMatch + (n - 1) * 7
                    : last - (new Date(y, m, last).getDay() - wd + 7) % 7 + (n + 1) * 7;
    return d >= 1 && d <= last ? [d] : [];
}

// Calls push(event, startMs) for each occurrence overlapping [from, to).
function expand(ev, from, to, push) {
    const dur = Math.max(ev.end - ev.start, 1);
    if (!ev.rrule) {
        if (ev.start < to && ev.start + dur > from) push(ev, ev.start);
        return;
    }
    const r = ev.rrule, s = new Date(ev.start);
    const Y = s.getFullYear(), Mo = s.getMonth(), D = s.getDate();
    const H = s.getHours(), Mi = s.getMinutes(), S = s.getSeconds();
    const at = (y, m, d) => new Date(y, m, d, H, Mi, S).getTime();
    let n = 0;

    // Without COUNT, skip straight to just before the range (periods are
    // upper bounds so the jump never overshoots).
    let i = 0;
    if (!r.count) {
        const period = { DAILY: 25 * 3600e3, WEEKLY: 7 * 25 * 3600e3, MONTHLY: 31 * DAY, YEARLY: 366 * DAY }[r.freq] * r.interval;
        i = Math.max(0, Math.floor((from - ev.start - dur) / period) - 1);
    }

    for (let guard = 0; guard < 20000; guard++, i++) {
        const k = i * r.interval;
        let cands = [];
        if (r.freq === "DAILY") {
            cands = [at(Y, Mo, D + k)];
        } else if (r.freq === "WEEKLY") {
            if (r.byday.length === 0) cands = [at(Y, Mo, D + 7 * k)];
            else {
                const weekStart = D - (s.getDay() - r.wkst + 7) % 7 + 7 * k;
                cands = r.byday.map(b => at(Y, Mo, weekStart + (b.wd - r.wkst + 7) % 7));
            }
        } else {
            const y = r.freq === "YEARLY" ? Y + k : Y + Math.floor((Mo + k) / 12);
            const months = r.freq === "YEARLY" ? (r.bymonth.length ? r.bymonth : [Mo]) : [(Mo + k) % 12];
            for (const m of months) {
                let days;
                if (r.byday.length) days = [].concat(...r.byday.map(b => nthWeekday(y, m, b.n, b.wd)));
                else days = (r.bymonthday.length ? r.bymonthday : [D])
                    .map(d => d < 0 ? daysIn(y, m) + d + 1 : d)
                    .filter(d => d >= 1 && d <= daysIn(y, m));
                for (const d of days) cands.push(at(y, m, d));
            }
        }
        cands.sort((a, b) => a - b);
        for (const t of cands) {
            if (t < ev.start) continue;
            if (t > r.until || (r.count && n >= r.count) || t >= to) return;
            n++;
            if (t + dur > from && ev.exdates.indexOf(t) < 0) push(ev, t);
        }
    }
}
