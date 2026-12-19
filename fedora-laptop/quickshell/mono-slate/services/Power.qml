pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Power state for the dashboard: CPU frequency policy, sched_ext scheduler,
// idle behaviour (hypridle) and power-profile daemon availability.
// Everything here is read-only; the controls live in Caffeine and in the
// PowerProfiles daemon (when present).
Singleton {
    id: root

    readonly property bool active: ShellState.dashboardOpen

    // ── CPU frequency policy (cpu0 is representative) ──────────────────────
    property string governor: ""
    property string epp: ""                 // energy_performance_preference
    property string driver: ""              // e.g. amd-pstate-epp

    // ── sched_ext ──────────────────────────────────────────────────────────
    property string scxState: ""            // "enabled" | "disabled" | ""
    property string scxScheduler: ""        // e.g. "lavd_1.0.x"

    // ── Idle (hypridle) ────────────────────────────────────────────────────
    property bool hypridleRunning: false
    // [{ seconds, action }] from hypridle.conf, ascending.
    property var idleSteps: []

    // ── Power profiles daemon (power-profiles-daemon / tuned-ppd) ──────────
    // Detected on the system bus before Quickshell's PowerProfiles is ever
    // touched, so a missing daemon doesn't produce warnings. On Fedora
    // (systemd) an activatable daemon counts too: D-Bus starts it on first use.
    property bool profilesAvailable: false

    readonly property string hypridleConfig: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        return (xdg && xdg.length > 0 ? xdg : Quickshell.env("HOME") + "/.config") + "/hypr/hypridle.conf";
    }

    // 45 s · 2.5 min · 5 min
    function describeIdle(step) {
        const s = step.seconds;
        if (s < 60) return s + " s";
        return (s % 60 === 0 ? s / 60 : (s / 60).toFixed(1)) + " min";
    }

    // Same path as the session menu: runs hyprlock directly, so it works
    // whether or not hypridle is running (loginctl lock-session needs it).
    function lockNow() { Session.run("lock"); }

    FileView {
        path: "/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor"
        printErrors: false
        onLoaded: root.governor = text().trim()
    }
    FileView {
        id: eppFile
        path: "/sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference"
        printErrors: false
        onLoaded: root.epp = text().trim()
    }
    FileView {
        path: "/sys/devices/system/cpu/cpu0/cpufreq/scaling_driver"
        printErrors: false
        onLoaded: root.driver = text().trim()
    }
    FileView {
        id: scxStateFile
        path: "/sys/kernel/sched_ext/state"
        printErrors: false
        onLoaded: root.scxState = text().trim()
    }
    FileView {
        id: scxOpsFile
        path: "/sys/kernel/sched_ext/root/ops"
        printErrors: false
        onLoaded: root.scxScheduler = text().trim()
        onLoadFailed: root.scxScheduler = ""
    }

    // Parse `listener { timeout = N  on-timeout = ... }` blocks.
    FileView {
        path: root.hypridleConfig
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const steps = [];
            const re = /listener\s*\{([^}]*)\}/g;
            let m;
            while ((m = re.exec(text())) !== null) {
                const body = m[1];
                const t = body.match(/^\s*timeout\s*=\s*(\d+)/m);
                const cmd = (body.match(/^\s*on-timeout\s*=\s*(.*)$/m) || [, ""])[1];
                if (!t) continue;
                const action = /lock/.test(cmd) ? "Lock"
                             : /dpms|display/.test(cmd) ? "Screen off"
                             : /suspend|sleep/.test(cmd) ? "Suspend"
                             : /brightness|dim/.test(cmd) ? "Dim"
                             : "Run command";
                steps.push({ seconds: Number(t[1]), action });
            }
            root.idleSteps = steps.sort((a, b) => a.seconds - b.seconds);
        }
    }

    Process {
        id: hypridleCheck
        command: ["sh", "-c", "pgrep -u \"$(id -u)\" -x hypridle >/dev/null"]
        onExited: code => root.hypridleRunning = code === 0
    }

    Process {
        id: ppdCheck
        running: true
        // busctl lists running and activatable names; dbus-send (ListNames)
        // only running ones, for systems without systemd.
        command: ["sh", "-c",
            "{ busctl --system list --no-legend --no-pager 2>/dev/null || " +
            "dbus-send --system --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus " +
            "org.freedesktop.DBus.ListNames 2>/dev/null; } | " +
            "grep -qE '(^|\")org\\.freedesktop\\.UPower\\.PowerProfiles(\"|[[:space:]]|$)'"]
        onExited: code => {
            root.profilesAvailable = code === 0;
            console.info("[mono-slate] power profiles daemon:", root.profilesAvailable ? "available" : "not found");
        }
    }

    // Values that can change at runtime: refresh while the panel is open.
    Timer {
        interval: Config.telemetry.sensorInterval * 2
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            eppFile.reload();
            scxStateFile.reload();
            scxOpsFile.reload();
            if (!hypridleCheck.running) hypridleCheck.running = true;
        }
    }
}
