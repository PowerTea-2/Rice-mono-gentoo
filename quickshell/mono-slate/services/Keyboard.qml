pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Caps Lock state from the kernel's keyboard LEDs
// (/sys/class/leds/<input>::capslock/brightness), discovered once.
// sysfs files can't be watched, so they're re-read every 400 ms; that's one
// tiny read per keyboard, no process spawns. On if any keyboard reports it.
Singleton {
    id: root

    property var ledPaths: []
    property var states: ({})
    readonly property bool capsLock: Object.values(states).some(v => v)

    Process {
        running: true
        command: ["sh", "-c", "for f in /sys/class/leds/*::capslock/brightness; do [ -r \"$f\" ] && echo \"$f\"; done; exit 0"]
        stdout: StdioCollector {
            onStreamFinished: root.ledPaths = text.split("\n").filter(l => l.length > 0)
        }
    }

    Instantiator {
        id: leds
        model: root.ledPaths
        delegate: FileView {
            required property string modelData
            path: modelData
            printErrors: false
            onLoaded: {
                const on = (parseInt(text()) || 0) > 0;
                if (root.states[modelData] === on) return;
                const next = Object.assign({}, root.states);
                next[modelData] = on;
                root.states = next;
            }
        }
    }

    Timer {
        interval: 400
        repeat: true
        running: root.ledPaths.length > 0
        onTriggered: {
            for (let i = 0; i < leds.count; i++) {
                const f = leds.objectAt(i);
                if (f) f.reload();
            }
        }
    }
}
