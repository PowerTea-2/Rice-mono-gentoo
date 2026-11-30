import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core

// Dot-matrix workspace strip for one monitor.
//   empty     · hollow dot
//   occupied  · filled grey dot
//   active    · white bar (wide)
//   urgent    · accent
// Click focuses, scroll cycles through existing workspaces (matches the
// existing SUPER + scroll bind).
Item {
    id: root

    required property HyprlandMonitor monitor

    readonly property int count: Math.max(1, Math.min(20, Config.bar.workspaceCount))
    readonly property int activeId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1

    // id -> HyprlandWorkspace for workspaces that currently exist.
    readonly property var existing: {
        const map = {};
        for (const ws of Hyprland.workspaces.values)
            if (ws.id > 0) map[ws.id] = ws;
        return map;
    }

    function dispatchFocus(target: string) {
        if (Hyprland.usingLua)
            Hyprland.dispatch(`hl.dsp.focus({ workspace = "${target}" })`);
        else
            Hyprland.dispatch(`workspace ${target}`);
    }

    implicitWidth: strip.implicitWidth + Theme.space.m * 2
    implicitHeight: Theme.barHeight

    Row {
        id: strip

        anchors.centerIn: parent
        spacing: Theme.space.xs

        Repeater {
            model: root.count

            Item {
                id: slot

                required property int index
                readonly property int wsId: index + 1
                readonly property var ws: root.existing[wsId] ?? null
                readonly property bool active: root.activeId === wsId
                readonly property bool occupied: ws !== null && ws.toplevels.values.length > 0
                readonly property bool urgent: ws !== null && ws.urgent

                width: dot.width + Theme.space.s * 2
                height: root.implicitHeight

                Rectangle {
                    id: dot

                    anchors.centerIn: parent
                    height: 6
                    width: slot.active ? 18 : 6
                    radius: 1
                    color: slot.urgent ? Theme.color.accent
                         : slot.active ? Theme.color.text
                         : slot.occupied ? Theme.color.textSecondary
                         : "transparent"
                    border.width: slot.active || slot.occupied || slot.urgent ? 0 : 1
                    border.color: hover.containsMouse ? Theme.color.textSecondary : Theme.color.textDisabled

                    Behavior on width { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Motion.hover } }
                }

                MouseArea {
                    id: hover

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (slot.ws) slot.ws.activate();
                        else root.dispatchFocus(String(slot.wsId));
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        property int _acc: 0
        onWheel: wheel => {
            _acc += wheel.angleDelta.y;
            if (Math.abs(_acc) < 120) return;
            root.dispatchFocus(_acc > 0 ? "e-1" : "e+1");
            _acc = 0;
        }
    }
}
