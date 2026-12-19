import QtQuick
import qs.core
import qs.components
import qs.services

// Built-in screen and keyboard backlight, night light and per-monitor
// information.
Column {
    id: root

    spacing: Theme.space.m

    // Hyprland doesn't push every monitor property as an event.
    Component.onCompleted: Display.refreshMonitors()
    onVisibleChanged: if (visible) Display.refreshMonitors()

    // ── Backlight ──────────────────────────────────────────────────────────
    Card {
        width: parent.width
        visible: Brightness.available || Brightness.kbdAvailable
        title: "BRIGHTNESS"
        trailing: Brightness.available ? Brightness.device.toUpperCase() : ""

        Row {
            width: parent.width
            visible: Brightness.available
            spacing: Theme.space.m

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                text: Icons.brightness(Brightness.level)
                color: Theme.color.textSecondary
            }

            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 22 - 48 - Theme.space.m * 2
                step: Brightness.step
                value: Brightness.level
                onMoved: v => Brightness.setLevel(v)
            }

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                width: 48
                horizontalAlignment: Text.AlignRight
                text: Math.round(Brightness.level * 100) + "%"
                font.pixelSize: Theme.size.small
            }
        }

        // Keyboard: one chip per step (most have 2-3), a slider beyond that.
        Row {
            width: parent.width
            visible: Brightness.kbdAvailable
            spacing: Theme.space.m

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                text: Icons.keyboardLight
                color: Theme.color.textSecondary
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: Brightness.kbdMax <= 5
                spacing: Theme.space.s

                Repeater {
                    model: Brightness.kbdMax <= 5 ? Brightness.kbdMax + 1 : 0

                    Chip {
                        id: kbdChip
                        required property int index
                        implicitHeight: 26
                        highlighted: Brightness.kbdRaw === index
                        onClicked: Brightness.setKbd(index)
                        Txt {
                            text: kbdChip.index === 0 ? "OFF" : kbdChip.index
                            color: kbdChip.highlighted ? Theme.color.text : Theme.color.textSecondary
                            font.pixelSize: Theme.size.tiny
                            font.letterSpacing: 1.2
                        }
                    }
                }
            }

            Slider {
                anchors.verticalCenter: parent.verticalCenter
                visible: Brightness.kbdMax > 5
                width: parent.width - 22 - Theme.space.m
                step: 1 / Math.max(1, Brightness.kbdMax)
                value: Brightness.kbdLevel
                onMoved: v => Brightness.setKbd(Math.round(v * Brightness.kbdMax))
            }
        }
    }

    // ── Night light ────────────────────────────────────────────────────────
    Card {
        width: parent.width
        title: "NIGHT LIGHT"
        trailing: Display.error !== "" ? Display.error.toUpperCase()
                : Display.nightLight && Display.external ? "ON  (EXTERNAL HYPRSUNSET)"
                : (Display.nightLight ? "ON" : "OFF") + (Display.scheduleNote !== "" ? "  ·  " + Display.scheduleNote : "")

        Row {
            width: parent.width
            spacing: Theme.space.m

            Chip {
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: 28
                highlighted: Display.nightLight
                onClicked: Display.setNightLight(!Display.nightLight)
                Glyph { text: Icons.nightLight; color: Display.nightLight ? Theme.color.accent : Theme.color.textSecondary }
            }

            Slider {
                id: temp
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 40 - 64 - Theme.space.m * 2
                step: 100 / (Display.maxTemperature - Display.minTemperature)
                // Left = warm. Mapped so the warm end is on the left.
                value: (Display.temperature - Display.minTemperature) / (Display.maxTemperature - Display.minTemperature)
                // Warm only while night light is actually on.
                fillColor: Display.nightLight ? Theme.color.warning : Theme.color.textSecondary
                onMoved: v => Display.setTemperature(Display.minTemperature + v * (Display.maxTemperature - Display.minTemperature))
            }

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                width: 64
                horizontalAlignment: Text.AlignRight
                text: Display.temperature + " K"
                font.pixelSize: Theme.size.small
            }
        }

        Txt {
            width: parent.width
            wrapMode: Text.WordWrap
            role: "sans"
            text: "Hardware brightness for external monitors needs DDC/CI (ddcutil), which isn't set up; the built-in screen is above."
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.small
        }
    }

    // ── Monitors ───────────────────────────────────────────────────────────
    Repeater {
        model: Display.monitors

        Card {
            id: mon
            required property var modelData
            readonly property var o: modelData.lastIpcObject || ({})

            width: root.width
            title: (o.name || modelData.name || "").toUpperCase()
            trailing: o.focused ? "FOCUSED" : ""

            KeyValue { label: "MODEL"; value: [mon.o.make, mon.o.model].filter(x => x).join(" ") || mon.o.description || "—" }
            KeyValue { label: "MODE"; value: Display.describeMode(mon.o) }
            KeyValue { label: "SCALE"; value: mon.o.scale !== undefined ? Number(mon.o.scale).toFixed(2) + "×" : "—" }
            KeyValue { label: "POSITION"; value: mon.o.x !== undefined ? `${mon.o.x}, ${mon.o.y}` : "—" }
            KeyValue { label: "VRR"; visible: mon.o.vrr !== undefined; value: mon.o.vrr ? "On" : "Off" }
            KeyValue { label: "FORMAT"; visible: !!mon.o.currentFormat; value: mon.o.currentFormat || "" }
            KeyValue {
                label: "CAPABLE"
                visible: value !== ""
                value: {
                    const h = mon.o.hardwareDetails || {};
                    return [h.vrrCapable ? "VRR" : "", h.hdr ? "HDR" : "", h.bt2020 ? "BT.2020" : ""].filter(x => x).join(" · ");
                }
            }
            KeyValue {
                label: "PHYSICAL"
                visible: !!mon.o.physicalWidth
                value: {
                    const w = mon.o.physicalWidth, h = mon.o.physicalHeight;
                    const diag = Math.sqrt(w * w + h * h) / 25.4;
                    return `${w}×${h} mm · ${diag.toFixed(1)}"`;
                }
            }
        }
    }
}
