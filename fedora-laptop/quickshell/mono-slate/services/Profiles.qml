pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.core

// Power profile (power-profiles-daemon or Fedora's tuned-ppd). PowerProfiles
// is only touched once Power has seen the daemon on the bus, so a system
// without one never starts its client.
Singleton {
    id: root

    readonly property bool available: Power.profilesAvailable
    // PowerProfile.PowerSaver | Balanced | Performance; -1 without a daemon.
    readonly property int current: available ? PowerProfiles.profile : -1
    readonly property bool saver: current === PowerProfile.PowerSaver
    readonly property bool performance: current === PowerProfile.Performance
    readonly property bool hasPerformance: available && PowerProfiles.hasPerformanceProfile
    readonly property var choices: hasPerformance
        ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
        : [PowerProfile.PowerSaver, PowerProfile.Balanced]
    // Why performance is held back ("" when it isn't).
    readonly property string degraded: !available ? ""
        : PowerProfiles.degradationReason === PerformanceDegradationReason.LapDetected ? "ON LAP"
        : PowerProfiles.degradationReason === PerformanceDegradationReason.HighTemperature ? "HOT" : ""
    // The daemon has been up long enough that a change is someone's choice,
    // not the initial property fetch.
    property bool settled: false

    function label(p: int): string {
        switch (p) {
        case PowerProfile.PowerSaver: return "POWER SAVER";
        case PowerProfile.Balanced: return "BALANCED";
        case PowerProfile.Performance: return "PERFORMANCE";
        default: return "—";
        }
    }

    function set(p: int) {
        if (!available || choices.indexOf(p) < 0 || p === current) return;
        PowerProfiles.profile = p;
    }

    function cycle() {
        if (!available) return;
        const i = choices.indexOf(current);
        set(choices[(i + 1) % choices.length]);
    }

    // Saver on, or back to balanced.
    function toggleSaver() {
        set(current === PowerProfile.PowerSaver ? PowerProfile.Balanced : PowerProfile.PowerSaver);
    }

    Timer {
        interval: 1500
        running: root.available && !root.settled
        onTriggered: root.settled = true
    }
}
