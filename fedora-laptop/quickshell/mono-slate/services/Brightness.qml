pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Screen and keyboard backlight.
//
// Devices are found once in sysfs: the screen by the kernel's preference
// (firmware, then platform, then raw: amdgpu_bl* on AMD), the keyboard as
// the first *::kbd_backlight LED. Writes go through logind's
// Session.SetBrightness, which lets the seat's user change them without
// root or udev rules; brightnessctl is the fallback.
//
// Screen levels are perceptual: raw = max · level^exponent. An OLED's light
// output follows the raw value, so linear steps all crowd into the bright
// end; with the exponent each step looks about as big as the last.
//
// sysfs can't be watched: values are re-read after each write and every few
// seconds (changes from elsewhere, such as the idle dim). Only changes made
// here (keys, gestures, sliders) raise the island.
Singleton {
    id: root

    // ── Screen ─────────────────────────────────────────────────────────────
    property string device: ""          // e.g. amdgpu_bl1
    property int max: 0
    property int raw: 0
    readonly property bool available: device !== "" && max > 0

    readonly property real exponent: Math.max(1, Math.min(4, Config.brightness.exponent))
    readonly property real minimum: Math.max(0.01, Math.min(0.5, Config.brightness.minimum))
    readonly property real step: Math.max(0.01, Math.min(0.25, Config.brightness.step))
    // Perceptual level, 0..1.
    readonly property real level: available ? Math.pow(Math.max(0, Math.min(1, raw / max)), 1 / exponent) : 0

    // ── Keyboard ───────────────────────────────────────────────────────────
    property string kbdDevice: ""       // e.g. asus::kbd_backlight
    property int kbdMax: 0
    property int kbdRaw: 0
    readonly property bool kbdAvailable: kbdDevice !== "" && kbdMax > 0
    readonly property real kbdLevel: kbdAvailable ? kbdRaw / kbdMax : 0

    // "screen" | "kbd": a change made here, for the island.
    signal adjusted(string which)

    // ── Mapping ────────────────────────────────────────────────────────────
    function rawFor(lvl: real): int {
        const l = Math.max(minimum, Math.min(1, lvl));
        return Math.max(1, Math.min(max, Math.round(max * Math.pow(l, exponent))));
    }

    function setLevel(lvl: real) {
        if (!available) return;
        writeScreen(rawFor(lvl));
    }

    // One step up (+1) or down (-1), landing on multiples of the step so the
    // numbers stay round. Always moves at least one raw unit.
    function stepScreen(dir: int) {
        if (!available || dir === 0) return;
        const target = Math.round((level + dir * step) / step) * step;
        let next = rawFor(target);
        if (next === raw) next = Math.max(1, Math.min(max, raw + (dir > 0 ? 1 : -1)));
        writeScreen(next);
    }

    function setKbd(value: int) {
        if (!kbdAvailable) return;
        writeKbd(Math.max(0, Math.min(kbdMax, value)));
    }

    function stepKbd(dir: int) { setKbd(kbdRaw + (dir > 0 ? 1 : -1)); }
    // Off → … → max → off (a single key on most keyboards).
    function cycleKbd() { if (kbdAvailable) writeKbd(kbdRaw >= kbdMax ? 0 : kbdRaw + 1); }

    // ── Writes ─────────────────────────────────────────────────────────────
    // Optimistic: the value shows at once; the latest request wins while a
    // write is still running (held keys, dragged sliders, gestures).
    property int pendingScreen: -1
    property int pendingKbd: -1
    property double lastWrite: 0

    function writeScreen(value: int) {
        raw = value;
        pendingScreen = value;
        lastWrite = Date.now();
        adjusted("screen");
        flush();
    }

    function writeKbd(value: int) {
        kbdRaw = value;
        pendingKbd = value;
        lastWrite = Date.now();
        adjusted("kbd");
        flush();
    }

    function flush() {
        if (writer.running) return;
        if (pendingScreen >= 0) {
            writer.command = writeCommand("backlight", device, pendingScreen);
            pendingScreen = -1;
        } else if (pendingKbd >= 0) {
            writer.command = writeCommand("leds", kbdDevice, pendingKbd);
            pendingKbd = -1;
        } else {
            return;
        }
        writer.running = true;
    }

    function writeCommand(subsystem: string, dev: string, value: int): var {
        return ["sh", "-c",
                "busctl call --quiet org.freedesktop.login1 /org/freedesktop/login1/session/auto " +
                "org.freedesktop.login1.Session SetBrightness ssu \"$1\" \"$2\" \"$3\" 2>/dev/null " +
                "|| brightnessctl --quiet --class=\"$1\" --device=\"$2\" set \"$3\"",
                "sh", subsystem, dev, String(value)];
    }

    Process {
        id: writer
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") console.warn("[mono-slate] brightness:", text.trim())
        }
        onExited: code => {
            if (code !== 0 && root.pendingScreen < 0 && root.pendingKbd < 0) {
                console.warn("[mono-slate] brightness: could not set (logind SetBrightness and brightnessctl failed)");
                // Show what the hardware really has.
                root.lastWrite = 0;
                if (root.available) screenFile.reload();
                if (root.kbdAvailable) kbdFile.reload();
            }
            root.flush();
        }
    }

    // ── Discovery ──────────────────────────────────────────────────────────
    Process {
        running: true
        command: ["sh", "-c",
            "best=''; rank=9; " +
            "for d in /sys/class/backlight/*; do " +
            "  [ -r \"$d/max_brightness\" ] || continue; " +
            "  case \"$(cat \"$d/type\" 2>/dev/null)\" in firmware) r=0;; platform) r=1;; raw) r=2;; *) r=3;; esac; " +
            "  if [ \"$r\" -lt \"$rank\" ]; then rank=$r; best=$d; fi; " +
            "done; " +
            "[ -n \"$best\" ] && echo \"screen ${best##*/} $(cat \"$best/max_brightness\")\"; " +
            "for k in /sys/class/leds/*::kbd_backlight; do " +
            "  [ -r \"$k/max_brightness\" ] && { echo \"kbd ${k##*/} $(cat \"$k/max_brightness\")\"; break; }; " +
            "done; exit 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.split("\n")) {
                    const f = line.trim().split(/\s+/);
                    if (f.length !== 3) continue;
                    const m = parseInt(f[2]) || 0;
                    if (f[0] === "screen") { root.device = f[1]; root.max = m; }
                    else if (f[0] === "kbd") { root.kbdDevice = f[1]; root.kbdMax = m; }
                }
                console.info("[mono-slate] backlight:", root.available ? root.device + " (max " + root.max + ")" : "none",
                             "· keyboard:", root.kbdAvailable ? root.kbdDevice + " (max " + root.kbdMax + ")" : "none");
            }
        }
    }

    // ── Reads ──────────────────────────────────────────────────────────────
    // A read that lands while a write is still on its way would undo the
    // optimistic value for a moment; skip those.
    function settledRead(): bool {
        return !writer.running && pendingScreen < 0 && pendingKbd < 0 && Date.now() - lastWrite > 400;
    }

    FileView {
        id: screenFile
        path: root.available ? "/sys/class/backlight/" + root.device + "/brightness" : ""
        printErrors: false
        onLoaded: {
            const v = parseInt(text());
            if (!isNaN(v) && root.settledRead()) root.raw = v;
        }
    }

    FileView {
        id: kbdFile
        path: root.kbdAvailable ? "/sys/class/leds/" + root.kbdDevice + "/brightness" : ""
        printErrors: false
        onLoaded: {
            const v = parseInt(text());
            if (!isNaN(v) && root.settledRead()) root.kbdRaw = v;
        }
    }

    Timer {
        interval: ShellState.dashboardOpen ? 1000 : 3000
        running: root.available || root.kbdAvailable
        repeat: true
        onTriggered: {
            if (root.available) screenFile.reload();
            if (root.kbdAvailable) kbdFile.reload();
        }
    }
}
