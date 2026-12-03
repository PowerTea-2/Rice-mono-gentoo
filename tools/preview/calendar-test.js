// Unit tests for services/ical.js and services/holidays.js (run by check.sh
// under node with TZ=Europe/Zagreb). The QML `.pragma library` line is
// stripped and each file is evaluated in its own scope.
"use strict";
const fs = require("fs");
const path = require("path");

function load(file, names) {
    const src = fs.readFileSync(path.join(__dirname, "../../quickshell/mono-slate/services", file), "utf8")
        .replace(/^\.pragma library\s*/, "");
    return new Function(src + "\nreturn {" + names.join(",") + "};")();
}

const I = load("ical.js", ["parse", "expand"]);
const H = load("holidays.js", ["easter", "forYear"]);

let failed = 0;
function eq(name, got, want) {
    const g = JSON.stringify(got), w = JSON.stringify(want);
    if (g !== w) { failed++; console.log("FAIL  " + name + "\n  got  " + g + "\n  want " + w); }
}
const ymd = d => d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
const at = t => { const d = new Date(t); return ymd(d) + " " + String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0"); };
function occ(ev, from, to) { const out = []; I.expand(ev, from.getTime(), to.getTime(), (e, t) => out.push(at(t))); return out; }

// Easter (Gregorian)
eq("easter 2024", ymd(H.easter(2024)), "2024-03-31");
eq("easter 2025", ymd(H.easter(2025)), "2025-04-20");
eq("easter 2026", ymd(H.easter(2026)), "2026-04-05");
eq("easter 2027", ymd(H.easter(2027)), "2027-03-28");

// Croatian public holidays 2026
const hol = H.forYear(2026, true, false).map(h => ymd(h.date) + " " + h.name);
eq("holiday count", hol.length, 14);
eq("corpus christi", hol.includes("2026-06-04 Corpus Christi"), true);
eq("statehood", hol.includes("2026-05-30 Statehood Day"), true);
eq("mother's day", H.forYear(2026, false, true).some(h => ymd(h.date) === "2026-05-10" && h.name === "Mother's Day"), true);

const ics = [
    "X-MONO-FILE:/c/personal/a.ics",
    "BEGIN:VCALENDAR",
    "BEGIN:VEVENT", "UID:1", "SUMMARY:Standup\\, team",
    "DTSTART;TZID=Europe/Zagreb:20261102T093000", "DTEND;TZID=Europe/Zagreb:20261102T094500",
    "RRULE:FREQ=WEEKLY;BYDAY=MO,WE,FR;UNTIL=20261231T000000Z",
    "EXDATE;TZID=Europe/Zagreb:20261204T093000",
    "BEGIN:VALARM", "TRIGGER:-PT5M", "SUMMARY:alarm", "END:VALARM",
    "END:VEVENT",
    "BEGIN:VEVENT", "UID:1", "RECURRENCE-ID;TZID=Europe/Zagreb:20261207T093000",
    "SUMMARY:Standup (moved)", "DTSTART;TZID=Europe/Zagreb:20261207T110000", "DURATION:PT30M", "END:VEVENT",
    "END:VCALENDAR",
    "X-MONO-FILE:/c/birthdays/b.ics",
    "BEGIN:VEVENT", "UID:2", "SUMMARY:Ana's birthday", "DTSTART;VALUE=DATE:19950312", "RRULE:FREQ=YEARLY", "END:VEVENT",
    "BEGIN:VEVENT", "UID:3", "SUMMARY:Dentist", "DTSTART:20261215T080000Z", "DTEND:20261215T090000Z", "END:VEVENT",
    "BEGIN:VEVENT", "UID:4", "SUMMARY:Review", "DTSTART:20260130T150000", "RRULE:FREQ=MONTHLY;BYDAY=-1FR;COUNT=12", "END:VEVENT",
    "BEGIN:VEVENT", "UID:5", "SUMMARY:Trip", "DTSTART;VALUE=DATE:20261228", "DTEND;VALUE=DATE:20270102", "END:VEVENT",
    "BEGIN:VEVENT", "UID:6", "SUMMARY:Gone", "STATUS:CANCELLED", "DTSTART:20261210T100000", "END:VEVENT",
].join("\r\n");

const evs = I.parse(ics, "/c");
const by = uid => evs.filter(e => e.uid === uid);
eq("parsed (cancelled dropped)", evs.length, 6);
eq("unescape + calendar", [by("1")[0].summary, by("1")[0].calendar, by("2")[0].calendar], ["Standup, team", "personal", "birthdays"]);

const dec = [new Date(2026, 11, 1), new Date(2026, 11, 8)];
eq("weekly BYDAY with EXDATE and moved instance",
   [].concat(...by("1").map(e => occ(e, dec[0], dec[1]))).sort(),
   ["2026-12-02 09:30", "2026-12-07 11:00"]);
eq("UNTIL stops the rule", occ(by("1")[0], new Date(2027, 0, 1), new Date(2027, 1, 1)), []);
eq("UTC time to local", occ(by("3")[0], dec[0], new Date(2027, 0, 1)), ["2026-12-15 09:00"]);
eq("yearly all-day", occ(by("2")[0], new Date(2027, 0, 1), new Date(2028, 0, 1)), ["2027-03-12 00:00"]);
const last = occ(by("4")[0], new Date(2020, 0, 1), new Date(2030, 0, 1));
eq("last Friday, COUNT=12", [last.length, last[0], last[11]], [12, "2026-01-30 15:00", "2026-12-25 15:00"]);
eq("multi-day overlaps range start", occ(by("5")[0], new Date(2026, 11, 31), new Date(2027, 0, 1)), ["2026-12-28 00:00"]);

if (failed) { console.log(failed + " calendar test(s) failed"); process.exit(1); }
console.log("calendar tests OK");
