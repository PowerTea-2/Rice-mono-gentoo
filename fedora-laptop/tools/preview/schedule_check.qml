import QtQuick
import QtQuick.Window
import qs.core
import qs.services

// Logic check for the night light schedule: it acts once per switch time
// (so a manual change holds until the next one), catches up on switch times
// missed while the shell wasn't running, and handles spans within a day and
// across midnight.
Window {
    width: 10; height: 10; visible: true

    function expect(cond, what) { if (!cond) throw new Error("schedule_check: " + what); }
    function at(day, h, m) { return new Date(2026, 11, day, h, m); }

    Component.onCompleted: {
        const D = Config.display;
        expect(Display.minutesOf("20:00") === 1200 && Display.minutesOf("7:05") === 425 && Display.minutesOf(" 00:00 ") === 0,
               "parses H:MM and HH:MM");
        expect(["24:00", "7", "7:5", "12:60", "ab:cd", ""].every(s => Display.minutesOf(s) === -1), "rejects malformed times");

        D.nightLight = false;
        D.nightLightFrom = "20:00";
        D.nightLightTo = "07:00";
        D.nightLightScheduleApplied = 0;
        D.nightLightSchedule = true;
        expect(Display.scheduleValid && Display.scheduleNote === "ON AT 20:00", "note says what comes next: " + Display.scheduleNote);

        Display.checkSchedule(at(15, 21, 0));
        expect(Display.nightLight && Display.scheduleNote === "OFF AT 07:00", "switched on inside the span");

        Display.setNightLight(false);                   // by hand
        for (const t of [at(15, 21, 1), at(15, 23, 59), at(16, 0, 0), at(16, 6, 59)]) Display.checkSchedule(t);
        expect(!Display.nightLight, "off by hand holds until the next switch time");
        Display.setNightLight(true);
        Display.checkSchedule(at(16, 7, 0));
        expect(!Display.nightLight, "off at 07:00");

        Display.setNightLight(true);                    // by hand, daytime
        Display.checkSchedule(at(16, 12, 0));
        expect(Display.nightLight, "on by hand in the day holds");
        Display.setNightLight(false);
        Display.checkSchedule(at(16, 20, 0));
        expect(Display.nightLight, "on at 20:00");

        // Shell not running across switch times: the latest one wins.
        Display.checkSchedule(at(18, 21, 30));
        expect(Display.nightLight, "missed several: evening, still on");
        Display.checkSchedule(at(20, 9, 0));
        expect(!Display.nightLight, "missed several: morning, off");

        // A span within one day.
        Display.setScheduleTimes("13:00", "15:30");
        expect(D.nightLightFrom === "13:00" && D.nightLightTo === "15:30" && D.nightLightScheduleApplied === 0,
               "new times apply afresh");
        Display.checkSchedule(at(21, 12, 59));
        expect(!Display.nightLight, "before a day span: off");
        D.nightLightScheduleApplied = 0;
        Display.checkSchedule(at(21, 14, 0));
        expect(Display.nightLight, "inside a day span: on");
        Display.checkSchedule(at(21, 15, 30));
        expect(!Display.nightLight, "after a day span: off");

        Display.setScheduleTimes("6:30", "bogus");
        expect(D.nightLightFrom === "06:30" && D.nightLightTo === "15:30", "good time normalised, malformed ignored");

        // Equal times or the schedule off: nothing happens.
        D.nightLightFrom = "08:00"; D.nightLightTo = "08:00"; D.nightLightScheduleApplied = 0;
        Display.checkSchedule(at(22, 9, 0));
        expect(!Display.nightLight && !Display.scheduleValid && Display.scheduleNote === "", "equal times: no schedule");
        D.nightLightFrom = "20:00"; D.nightLightTo = "07:00";
        Display.setSchedule(false);
        Display.checkSchedule(at(22, 21, 0));
        expect(!Display.nightLight, "schedule off: nothing happens");

        Display.setSchedule(true);
        expect(D.nightLightScheduleApplied === 0, "switching the schedule on applies it afresh");
        Display.checkSchedule(at(22, 21, 0));
        expect(Display.nightLight, "and acts right away");

        Display.setSchedule(false);
        Display.setNightLight(false);
        console.log("schedule_check OK");
    }
}
