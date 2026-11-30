pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// hwmon sensors (CPU/GPU/NVMe temperatures, GPU power/fan/clock) and CPU
// frequency. Paths are discovered once at startup; nothing is hardcoded.
// Values are read through FileView, and only while the dashboard is open.
//
// A value is NaN when this machine doesn't expose it; the UI hides those.
Singleton {
    id: root

    readonly property bool active: ShellState.dashboardOpen

    // key -> sysfs path, from discovery.
    property var paths: ({})
    // key -> latest raw numeric value.
    property var raw: ({})

    function value(key) { return key in raw ? raw[key] : NaN; }

    // Units normalised for display.
    readonly property real cpuTemp: value("cpuTemp") / 1000          // °C
    readonly property real gpuEdge: value("gpu_edge") / 1000
    readonly property real gpuJunction: value("gpu_junction") / 1000
    readonly property real gpuMem: value("gpu_mem") / 1000
    readonly property real gpuPower: value("gpuPower") / 1e6          // W
    readonly property real gpuPowerCap: value("gpuPowerCap") / 1e6
    readonly property real gpuFan: value("gpuFan")                    // RPM
    readonly property real gpuFanMax: value("gpuFanMax")
    readonly property real gpuSclk: value("gpuSclk") / 1e6            // MHz
    readonly property real gpuMclk: value("gpuMclk") / 1e6
    readonly property real nvmeTemp: value("nvmeTemp") / 1000

    property real cpuFreqAvg: NaN      // MHz
    property real cpuFreqMax: NaN

    // Keys that never change while running; read once.
    readonly property var staticKeys: ["gpuPowerCap", "gpuFanMax"]

    // Emits "key=path" for each sensor found. Labels are read from sysfs so
    // the mapping follows the driver, not a fixed hwmon index.
    Process {
        running: true
        command: ["sh", "-c", `
            for h in /sys/class/hwmon/hwmon*; do
                n=$(cat "$h/name" 2>/dev/null)
                case "$n" in
                k10temp|zenpower|coretemp)
                    [ -r "$h/temp1_input" ] && echo "cpuTemp=$h/temp1_input" ;;
                amdgpu)
                    for t in "$h"/temp*_label; do
                        [ -r "$t" ] && echo "gpu_$(cat "$t")=\${t%_label}_input"
                    done
                    if [ -r "$h/power1_average" ]; then echo "gpuPower=$h/power1_average"
                    elif [ -r "$h/power1_input" ]; then echo "gpuPower=$h/power1_input"; fi
                    [ -r "$h/power1_cap" ] && echo "gpuPowerCap=$h/power1_cap"
                    [ -r "$h/fan1_input" ] && echo "gpuFan=$h/fan1_input"
                    [ -r "$h/fan1_max" ] && echo "gpuFanMax=$h/fan1_max"
                    [ -r "$h/freq1_input" ] && echo "gpuSclk=$h/freq1_input"
                    [ -r "$h/freq2_input" ] && echo "gpuMclk=$h/freq2_input" ;;
                nvme)
                    [ -r "$h/temp1_input" ] && echo "nvmeTemp=$h/temp1_input" ;;
                esac
            done
            exit 0`]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const line of text.split("\n")) {
                    const eq = line.indexOf("=");
                    if (eq <= 0) continue;
                    const key = line.slice(0, eq);
                    if (!(key in found)) found[key] = line.slice(eq + 1);   // first device wins
                }
                root.paths = found;
                console.info("[mono-slate] sensors:", Object.keys(found).join(", ") || "none");
            }
        }
    }

    Instantiator {
        id: readers

        model: Object.keys(root.paths)

        delegate: FileView {
            required property string modelData

            path: root.paths[modelData]
            printErrors: false
            onLoaded: {
                const v = parseFloat(text());
                if (isNaN(v) || root.raw[modelData] === v) return;
                const next = Object.assign({}, root.raw);
                next[modelData] = v;
                root.raw = next;
            }
        }
    }

    // CPU frequency: all cores from one file.
    FileView {
        id: cpuinfo

        path: "/proc/cpuinfo"
        printErrors: false
        // Keep the default preload: with preload off, reload() does not read.
        onLoaded: {
            let sum = 0, max = 0, n = 0;
            for (const line of text().split("\n")) {
                if (!line.startsWith("cpu MHz")) continue;
                const v = parseFloat(line.slice(line.indexOf(":") + 1));
                if (isNaN(v)) continue;
                sum += v; n++;
                if (v > max) max = v;
            }
            if (n > 0) {
                root.cpuFreqAvg = sum / n;
                root.cpuFreqMax = max;
            }
        }
    }

    Timer {
        interval: Config.telemetry.sensorInterval
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            for (let i = 0; i < readers.count; i++) {
                const r = readers.objectAt(i);
                if (r && (root.staticKeys.indexOf(r.modelData) < 0 || !(r.modelData in root.raw)))
                    r.reload();
            }
            cpuinfo.reload();
        }
    }
}
