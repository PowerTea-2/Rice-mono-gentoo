pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.core

// Laptop battery from UPower. Charge, state and times come from the display
// device (UPower's aggregate of every system battery); health comes from the
// physical batteries, which are the ones that know their design capacity.
// Low and critical warnings fire once per discharge, on the way down.
Singleton {
    id: root

    readonly property UPowerDevice device: UPower.displayDevice
    // Physical system batteries (not mice, headsets or UPSes).
    readonly property var batteries: UPower.devices.values.filter(d => d && d.isLaptopBattery)

    // Where readings come from: the aggregate once UPower has filled it in,
    // else the first battery.
    readonly property UPowerDevice source: device.ready && device.isPresent && device.type === UPowerDeviceType.Battery
                                           ? device : batteries.length > 0 ? batteries[0] : null

    readonly property bool available: source !== null
    readonly property real fraction: available ? Math.max(0, Math.min(1, source.percentage)) : 0
    readonly property int percent: Math.round(fraction * 100)
    readonly property int state: available ? source.state : UPowerDeviceState.Unknown

    // Mains power present (charging, full, or held below a charge limit).
    readonly property bool plugged: available && !UPower.onBattery
    readonly property bool charging: state === UPowerDeviceState.Charging
    readonly property bool full: plugged && (state === UPowerDeviceState.FullyCharged || percent >= 100)
    // Plugged in but not charging: a charge threshold or a firmware hold.
    readonly property bool holding: plugged && !charging && !full
    readonly property bool low: available && !plugged && percent <= Config.battery.low
    readonly property bool critical: available && !plugged && percent <= Config.battery.critical

    // Seconds to empty (on battery) or full (charging); 0 while UPower estimates.
    readonly property real timeLeft: !available ? 0 : charging ? source.timeToFull : !plugged ? source.timeToEmpty : 0
    // Watts in or out (UPower reports it unsigned).
    readonly property real rate: available ? Math.abs(source.changeRate) : 0
    // Wear: full capacity now against new, from the first battery that knows it.
    readonly property real health: {
        for (const b of batteries) if (b.healthSupported) return Math.max(0, Math.min(100, b.healthPercentage));
        return NaN;
    }
    readonly property string model: batteries.length > 0 ? batteries[0].model : ""

    readonly property string stateLabel: !available ? "NO BATTERY"
        : charging ? "CHARGING"
        : full ? "FULL"
        : holding ? "PLUGGED IN"
        : critical ? "CRITICAL"
        : low ? "LOW" : "ON BATTERY"

    // "2 h 05 min" / "45 min"; "" when unknown.
    function formatTime(seconds: real): string {
        if (!(seconds > 0)) return "";
        const m = Math.round(seconds / 60);
        if (m < 60) return m + " min";
        return Math.floor(m / 60) + " h " + String(m % 60).padStart(2, "0") + " min";
    }

    // "1 h 20 min left" / "40 min to full" / "".
    readonly property string timeLabel: {
        const t = formatTime(timeLeft);
        if (t === "") return "";
        return charging ? t + " to full" : t + " left";
    }

    // ── Warnings ───────────────────────────────────────────────────────────
    // "plug" | "unplug" | "low" | "critical": what the island last showed.
    property string event: ""
    property bool warnedLow: false
    property bool warnedCritical: false
    // Ignore the startup settle (UPower fills properties asynchronously).
    property bool armed: false
    signal alerted(string event)

    function raise(e: string) {
        event = e;
        alerted(e);
    }

    onPluggedChanged: {
        if (plugged) {
            warnedLow = false;
            warnedCritical = false;
        }
        if (armed) raise(plugged ? "plug" : "unplug");
    }

    onLowChanged: if (low && armed && !warnedLow) { warnedLow = true; raise("low"); }
    onCriticalChanged: {
        if (!critical || !armed || warnedCritical) return;
        warnedCritical = true;
        warnedLow = true;
        raise("critical");
        Quickshell.execDetached(["notify-send", "--app-name=MONO SLATE", "--urgency=critical",
                                 "--icon=battery-caution", "Battery critical",
                                 root.percent + "% left. Plug in now."]);
    }

    Timer {
        interval: 3000
        running: true
        onTriggered: {
            root.armed = true;
            // Started below a threshold: warn once now.
            if (root.critical) root.criticalChanged();
            else if (root.low) root.lowChanged();
        }
    }

    // ── History (one sample a minute, an hour kept) for the dashboard ──────
    property var history: []

    Timer {
        interval: 60000
        running: root.available
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const next = root.history.concat([root.fraction]);
            root.history = next.length > 60 ? next.slice(next.length - 60) : next;
        }
    }
}
