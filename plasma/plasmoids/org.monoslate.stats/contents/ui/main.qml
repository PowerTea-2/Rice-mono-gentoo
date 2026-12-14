pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.ksysguard.sensors as Sensors

// Compact telemetry, as in the bar: LABEL ▮▮▮▯▯ 42 for CPU, RAM and GPU.
// Values come from ksystemstats, the daemon behind System Monitor.
PlasmoidItem {
    id: root

    readonly property Tokens tk: Tokens {}

    Sensors.Sensor { id: cpu; sensorId: "cpu/all/usage" }
    Sensors.Sensor { id: ram; sensorId: "memory/physical/usedPercent" }
    Sensors.Sensor { id: gpu; sensorId: "gpu/all/usage" }

    readonly property var stats: [
        { label: "CPU", sensor: cpu, shown: Plasmoid.configuration.showCpu },
        { label: "RAM", sensor: ram, shown: Plasmoid.configuration.showRam },
        // Hidden until the GPU plugin reports a load sensor.
        { label: "GPU", sensor: gpu, shown: Plasmoid.configuration.showGpu && gpu.status === Sensors.Sensor.Ready },
    ]

    preferredRepresentation: fullRepresentation
    toolTipMainText: i18nc("@info:tooltip", "System load")
    toolTipSubText: stats.filter(s => s.shown)
        .map(s => `${s.label} ${Math.round(Number(s.sensor.value) || 0)} %`).join("   ")

    fullRepresentation: Item {
        Layout.minimumWidth: row.implicitWidth
        Layout.preferredWidth: row.implicitWidth
        Layout.maximumWidth: row.implicitWidth
        Layout.fillHeight: true

        Row {
            id: row

            anchors.verticalCenter: parent.verticalCenter
            spacing: root.tk.spaceXS

            Repeater {
                model: root.stats

                Item {
                    id: stat

                    required property var modelData
                    readonly property real value: Math.max(0, Math.min(1, (Number(modelData.sensor.value) || 0) / 100))
                    readonly property bool alert: value >= 0.9

                    visible: modelData.shown
                    width: visible ? cells.implicitWidth + root.tk.spaceM * 2 : 0
                    height: cells.implicitHeight

                    Row {
                        id: cells

                        anchors.centerIn: parent
                        spacing: root.tk.spaceS

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: stat.modelData.label
                            color: root.tk.textMuted
                            font.family: root.tk.mono
                            font.pixelSize: root.tk.tiny
                            font.letterSpacing: 1.2
                            renderType: Text.NativeRendering
                        }

                        // Segmented meter: five 3×9 cells, lit in proportion.
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Repeater {
                                model: 5

                                Rectangle {
                                    required property int index

                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 3
                                    height: 9
                                    radius: 0.5
                                    color: index < Math.round(stat.value * 5)
                                        ? (stat.alert ? root.tk.accent : root.tk.text)
                                        : root.tk.border

                                    Behavior on color { ColorAnimation { duration: root.tk.animHover } }
                                }
                            }
                        }

                        Text {
                            id: readout

                            anchors.verticalCenter: parent.verticalCenter
                            // Fixed width so neighbours don't shift as digits change.
                            width: Math.max(implicitWidth, widest.width)
                            text: Math.round(stat.value * 100).toString()
                            color: stat.alert ? root.tk.accent : root.tk.text
                            font.family: root.tk.mono
                            font.pixelSize: root.tk.small
                            font.letterSpacing: 0.4
                            renderType: Text.NativeRendering

                            TextMetrics {
                                id: widest
                                font: readout.font
                                text: "100"
                            }
                        }
                    }
                }
            }
        }
    }
}
