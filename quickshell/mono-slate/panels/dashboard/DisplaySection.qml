import QtQuick
import qs.core
import qs.components
import qs.services

// Night light and per-monitor information.
Column {
    id: root

    spacing: Theme.space.m

    // Hyprland doesn't push every monitor property as an event.
    Component.onCompleted: Display.refreshMonitors()
    onVisibleChanged: if (visible) Display.refreshMonitors()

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
            text: "Hardware brightness for external monitors needs DDC/CI (ddcutil), which isn't set up, so it isn't offered here."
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
