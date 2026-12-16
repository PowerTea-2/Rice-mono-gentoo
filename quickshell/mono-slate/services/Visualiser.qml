pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Audio spectrum from cava (raw ASCII output, one frame per line).
// cava runs only while something is playing AND a visible consumer wants it
// (the dashboard, or the bar strip if enabled); otherwise it's stopped and
// the bars decay to zero. Input method is left to cava's own default, so it
// uses whatever already works with your cava setup.
Singleton {
    id: root

    readonly property int bars: Math.max(8, Math.min(48, Config.visualiser.bars))
    // Set while the island's media peek is open (island layout).
    property bool peek: false
    readonly property bool wanted: Config.visualiser.enabled && Media.playing
                                   && (ShellState.dashboardOpen || Config.visualiser.inBar || peek)
    readonly property bool running: cava.running

    // 0..1 per bar, low frequencies first.
    property var values: new Array(bars).fill(0)
    // Smoothed loudness of the low end (kick/bass), 0..1, and a beat pulse
    // that flips on each detected onset. The mascot dances to these.
    property real level: 0
    property int beat: 0
    property real _avg: 0
    property double _lastBeat: 0

    readonly property string confPath: Quickshell.cachePath("cava.conf")

    readonly property string conf: [
        "[general]",
        `bars = ${bars}`,
        `framerate = ${Math.max(10, Math.min(60, Config.visualiser.framerate))}`,
        "autosens = 1",
        "[output]",
        "method = raw",
        "raw_target = /dev/stdout",
        "data_format = ascii",
        "ascii_max_range = 100",
        "bar_delimiter = 59",
        "frame_delimiter = 10",
        "channels = mono",
        "[smoothing]",
        "noise_reduction = 70",
        ""
    ].join("\n")

    FileView {
        id: confFile
        path: root.confPath
        printErrors: false
        blockWrites: true
    }

    // Rewrite the config when it changes (bar count / framerate), before use.
    onConfChanged: confFile.setText(conf)
    Component.onCompleted: confFile.setText(conf)

    Process {
        id: cava
        running: root.wanted
        command: ["cava", "-p", root.confPath]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => root.frame(line)
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") console.warn("[mono-slate] cava:", text.trim())
        }
        onRunningChanged: if (!running) decay.start()
    }

    function frame(line) {
        const parts = line.split(";");
        const n = root.bars;
        const v = new Array(n);
        for (let i = 0; i < n; i++) v[i] = Math.min(1, (parseInt(parts[i]) || 0) / 100);
        root.values = v;

        // Onset: low-end energy jumps well above its running average.
        const lows = Math.max(1, Math.floor(n / 6));
        let e = 0;
        for (let i = 0; i < lows; i++) e += v[i];
        e /= lows;
        root.level = root.level * 0.6 + e * 0.4;
        root._avg = root._avg * 0.92 + e * 0.08;
        // Refractory period so one kick doesn't count as several beats.
        const now = Date.now();
        if (e > 0.25 && e > root._avg * 1.35 && now - root._lastBeat > 180) {
            root._lastBeat = now;
            root.beat++;
        }
    }

    // Ease the bars down after cava stops instead of freezing mid-frame.
    Timer {
        id: decay
        interval: 33
        repeat: true
        onTriggered: {
            let any = false;
            const v = root.values.map(x => { const y = x * 0.8; if (y > 0.01) any = true; return y > 0.01 ? y : 0; });
            root.values = v;
            root.level *= 0.8;
            if (!any) stop();
        }
    }
}
