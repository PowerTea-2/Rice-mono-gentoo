import QtQuick
import qs.core
import qs.components
import qs.services

// Sleep prevention, idle timeline, power profile (when a daemon exists),
// and the CPU's frequency policy / scheduler for reference.
Column {
    id: root

    spacing: Theme.space.m

    // ── Sleep ──────────────────────────────────────────────────────────────
    Row {
        width: parent.width
        spacing: Theme.space.m
        readonly property real cell: (width - spacing) / 2

        Toggle {
            width: parent.cell
            glyph: Icons.coffee
            label: "Caffeine"
            checked: Caffeine.active
            busy: Caffeine.busy
            available: Caffeine.available
            detail: !Caffeine.available ? "SCRIPT MISSING" : checked ? "SLEEP + IDLE BLOCKED" : "OFF"
            onToggled: Caffeine.toggle()
        }

        Toggle {
            width: parent.cell
            glyph: Icons.lock
            label: "Lock now"
            checked: false
            detail: "HYPRLOCK"
            onToggled: {
                ShellState.closeOverlay();
                Power.lockNow();
            }
        }
    }

    // ── Idle timeline ──────────────────────────────────────────────────────
    Card {
        width: parent.width
        title: "IDLE"
        trailing: !Power.hypridleRunning ? "HYPRIDLE NOT RUNNING"
                : Caffeine.active ? "PAUSED BY CAFFEINE" : "HYPRIDLE"

        Repeater {
            model: Power.idleSteps
            KeyValue {
                required property var modelData
                label: Power.describeIdle(modelData).toUpperCase()
                value: modelData.action
                valueColor: Caffeine.active ? Theme.color.textMuted : Theme.color.text
            }
        }

        Txt {
            visible: Power.idleSteps.length === 0
            text: "No listeners found in hypridle.conf"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.small
        }
    }

    // ── Power profile (power-profiles-daemon / tuned-ppd only) ─────────────
    Loader {
        width: parent.width
        active: Power.profilesAvailable
        visible: active
        source: "PowerProfileCard.qml"
    }

    // ── CPU policy ─────────────────────────────────────────────────────────
    Card {
        width: parent.width
        title: "CPU POLICY"

        KeyValue { label: "DRIVER"; visible: value !== ""; value: Power.driver }
        KeyValue { label: "GOVERNOR"; visible: value !== ""; value: Power.governor }
        KeyValue { label: "ENERGY PREFERENCE"; visible: value !== ""; value: Power.epp.replace(/_/g, " ") }
        KeyValue {
            label: "SCHEDULER"
            value: Power.scxState === "enabled" && Power.scxScheduler !== ""
                   ? "sched_ext: " + Power.scxScheduler
                   : "Kernel default (EEVDF)"
        }
    }
}
