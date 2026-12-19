import QtQuick
import qs.core
import qs.components
import qs.services

// Battery, sleep prevention, idle timeline, power profile (when a daemon
// exists), and the CPU's frequency policy / scheduler for reference.
Column {
    id: root

    spacing: Theme.space.m

    // ── Battery ────────────────────────────────────────────────────────────
    Card {
        id: batteryCard
        width: parent.width
        visible: Battery.available
        title: "BATTERY"
        trailing: Battery.stateLabel

        readonly property color ink: Battery.critical ? Theme.color.accent
                                   : Battery.low ? Theme.color.warning : Theme.color.text

        Item {
            width: parent.width
            height: 44

            Glyph {
                id: batteryGlyph
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                text: Icons.battery(Battery.fraction, Battery.charging)
                color: batteryCard.ink
                font.pixelSize: 26
            }

            Txt {
                id: batteryFigure
                anchors { left: batteryGlyph.right; leftMargin: Theme.space.m; verticalCenter: parent.verticalCenter }
                role: "display"
                text: Battery.percent + "%"
                color: batteryGlyph.color
                font.pixelSize: 34
                font.weight: Font.Bold
            }

            Column {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 2
                Txt {
                    anchors.right: parent.right
                    text: Battery.timeLabel !== "" ? Battery.timeLabel.toUpperCase()
                        : Battery.full ? "FULL" : Battery.holding ? "NOT CHARGING" : "ESTIMATING"
                    font.pixelSize: Theme.size.small
                    font.letterSpacing: 1.0
                }
                Txt {
                    anchors.right: parent.right
                    visible: Battery.rate > 0.05
                    text: (Battery.charging ? "IN " : "OUT ") + Battery.rate.toFixed(1) + " W"
                    color: Theme.color.textMuted
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.2
                }
            }
        }

        UsageBar {
            width: parent.width
            value: Battery.fraction
            alertAt: 2              // the figure carries the warning colour
        }

        // The last hour, a sample a minute.
        Graph {
            width: parent.width
            height: 32
            visible: Battery.history.length > 1
            values: Battery.history
            maximum: 1
            capacity: 60
            lineColor: Theme.color.textSecondary
            fillOpacity: 0.08
        }

        KeyValue {
            label: "HEALTH"
            visible: !isNaN(Battery.health)
            value: isNaN(Battery.health) ? "" : Math.round(Battery.health) + "%"
            valueColor: Battery.health < 70 ? Theme.color.warning : Theme.color.text
        }
        KeyValue { label: "MODEL"; visible: Battery.model !== ""; value: Battery.model }
        KeyValue {
            label: "WARNINGS"
            value: "LOW " + Config.battery.low + "%  ·  CRITICAL " + Config.battery.critical + "%"
        }
    }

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
    PowerProfileCard {
        width: parent.width
        visible: Profiles.available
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
