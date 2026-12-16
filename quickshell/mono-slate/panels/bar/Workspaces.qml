import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.components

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

    // Special workspaces (scratchpads) that exist, and the one shown on this
    // monitor, tracked from Hyprland's activespecial event
    // ("special:name,MONITOR", or ",MONITOR" when hidden).
    // The configured scratchpad is always listed (null workspace until its
    // first window opens); any other special workspace appears while it exists.
    readonly property string scratchName: Config.bar.scratchpad ? "special:" + Config.bar.scratchpad : ""
    readonly property var specials: {
        const live = Hyprland.workspaces.values.filter(ws => ws.id < 0 && ws.name.startsWith("special:"));
        const out = live.map(ws => ({ name: ws.name, ws }));
        if (scratchName && !live.some(ws => ws.name === scratchName))
            out.unshift({ name: scratchName, ws: null });
        return out;
    }
    property string shownSpecial: ""
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "activespecial" || !root.monitor) return;
            const comma = event.data.lastIndexOf(",");
            if (event.data.slice(comma + 1) === root.monitor.name) root.shownSpecial = event.data.slice(0, comma);
        }
    }

    function openSpecial(entry) {
        if (entry.ws === null && entry.name === scratchName) {
            Quickshell.execDetached(Config.bar.scratchpadCommand);
            return;
        }
        toggleSpecial(entry.name);
    }

    function toggleSpecial(name: string) {
        const bare = name.replace(/^special:/, "");
        if (Hyprland.usingLua)
            Hyprland.dispatch(`hl.dsp.workspace.toggle_special("${bare}")`);
        else
            Hyprland.dispatch(`togglespecialworkspace ${bare}`);
    }

    function dispatchFocus(target: string) {
        if (Hyprland.usingLua)
            Hyprland.dispatch(`hl.dsp.focus({ workspace = "${target}" })`);
        else
            Hyprland.dispatch(`workspace ${target}`);
    }

    implicitWidth: strip.implicitWidth + Theme.space.m * 2
    implicitHeight: Theme.barHeight

    // Active workspace: one white bar that travels between the slots. Its
    // leading edge runs ahead of the trailing one, so it stretches on the
    // way and snaps back into a bar when it lands.
    property int _lastActive: activeId
    property bool _movingRight: true
    onActiveIdChanged: {
        _movingRight = activeId >= _lastActive;
        _lastActive = activeId;
    }

    Rectangle {
        id: indicator

        readonly property Item target: root.activeId >= 1 && root.activeId <= root.count ? slots.itemAt(root.activeId - 1) : null
        readonly property real targetLeft: target ? strip.x + target.x + (target.width - root.activeWidth) / 2 : 0
        property real leftEdge: targetLeft
        property real rightEdge: targetLeft + root.activeWidth

        x: Math.min(leftEdge, rightEdge - 2)
        width: Math.max(2, rightEdge - leftEdge)
        anchors.verticalCenter: parent.verticalCenter
        height: 6
        radius: 1
        color: Theme.color.text
        visible: target !== null

        Behavior on leftEdge {
            enabled: Motion.enabled
            SpringAnimation {
                spring: root._movingRight ? Motion.spring * 0.6 : Motion.spring * 1.6
                damping: root._movingRight ? Motion.springDamping : Motion.springDampingFirm
                epsilon: 0.25
            }
        }
        Behavior on rightEdge {
            enabled: Motion.enabled
            SpringAnimation {
                spring: root._movingRight ? Motion.spring * 1.6 : Motion.spring * 0.6
                damping: root._movingRight ? Motion.springDampingFirm : Motion.springDamping
                epsilon: 0.25
            }
        }
    }

    readonly property int activeWidth: 18

    Row {
        id: strip

        anchors.centerIn: parent
        spacing: Theme.space.xs

        Repeater {
            id: slots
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
                    width: slot.active ? root.activeWidth : 6
                    radius: 1
                    // The active one is drawn by the travelling indicator.
                    color: slot.urgent ? Theme.color.accent
                         : slot.active ? "transparent"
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

        // Scratchpads: a small console glyph each, bright while shown.
        Repeater {
            model: root.specials

            Item {
                id: sp
                required property var modelData
                readonly property bool shown: root.shownSpecial === modelData.name
                width: glyph.implicitWidth + Theme.space.s * 2
                height: root.implicitHeight

                Glyph {
                    id: glyph
                    anchors.centerIn: parent
                    text: Icons.scratchpad
                    font.pixelSize: Theme.size.small
                    color: sp.shown || spHover.containsMouse ? Theme.color.text
                         : sp.modelData.ws ? Theme.color.textSecondary : Theme.color.textMuted
                    Behavior on color { ColorAnimation { duration: Motion.hover } }
                }

                MouseArea {
                    id: spHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openSpecial(sp.modelData)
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
