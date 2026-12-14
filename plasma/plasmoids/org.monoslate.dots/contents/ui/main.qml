pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus
import org.kde.kcmutils as KCM

// Virtual desktops as the bar's workspace dots:
//   empty     · hollow dot
//   occupied  · filled grey dot
//   current   · light bar (wide)
//   attention · accent
// Click switches, scroll steps through them. Desktops are switched through
// KWin's D-Bus interface: VirtualDesktopInfo has no invokable switch.
PlasmoidItem {
    id: root

    readonly property Tokens tk: Tokens {}

    readonly property int desktops: info.numberOfDesktops
    readonly property int slots: Math.max(Plasmoid.configuration.slots, desktops)

    // desktop id -> true, rebuilt from the tasks model (see scan()).
    property var occupied: ({})
    property var urgent: ({})

    TaskManager.VirtualDesktopInfo {
        id: info
    }

    // Every window on every desktop, one row each.
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
    }

    // Coalesce bursts of model signals (a window opening emits several).
    Timer {
        id: rescan
        interval: 50
        onTriggered: root.scan()
    }

    Connections {
        target: tasks
        function onDataChanged() { rescan.restart(); }
        function onRowsInserted() { rescan.restart(); }
        function onRowsRemoved() { rescan.restart(); }
        function onModelReset() { rescan.restart(); }
        function onLayoutChanged() { rescan.restart(); }
    }

    Component.onCompleted: scan()

    function scan() {
        const occ = {};
        const urg = {};
        const R = TaskManager.AbstractTasksModel;
        for (let i = 0; i < tasks.count; ++i) {
            const idx = tasks.index(i, 0);
            // Skip startup notifications, pager-hidden windows and sticky ones
            // (a window on all desktops would mark every dot).
            if (!tasks.data(idx, R.IsWindow) || tasks.data(idx, R.SkipPager)
                    || tasks.data(idx, R.IsOnAllVirtualDesktops))
                continue;
            const attention = tasks.data(idx, R.IsDemandingAttention);
            for (const d of tasks.data(idx, R.VirtualDesktops) || []) {
                occ[d] = true;
                if (attention)
                    urg[d] = true;
            }
        }
        occupied = occ;
        urgent = urg;
    }

    function kwin(path, iface, member, signature, args) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin", path, iface, member, signature, arguments: args,
        });
    }

    // Switch to slot `n` (0-based), first adding desktops up to it if needed.
    // KWin handles calls from one connection in order.
    function activate(n) {
        for (let pos = desktops; pos <= n; ++pos)
            kwin("/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager", "createDesktop", "(us)",
                 [pos, ""]);
        kwin("/KWin", "org.kde.KWin", "setCurrentDesktop", "(i)", [n + 1]);
    }

    function step(forward) {
        kwin("/KWin", "org.kde.KWin", forward ? "nextDesktop" : "previousDesktop", "", []);
    }

    readonly property int currentIndex: info.desktopIds.indexOf(info.currentDesktop)

    preferredRepresentation: fullRepresentation
    toolTipMainText: info.desktopNames[currentIndex] ?? ""
    toolTipSubText: ""

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18nc("@action:inmenu", "Add Virtual Desktop")
            icon.name: "list-add"
            onTriggered: root.kwin("/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager",
                                   "createDesktop", "(us)", [root.desktops, ""])
        },
        PlasmaCore.Action {
            text: i18nc("@action:inmenu", "Remove Last Virtual Desktop")
            icon.name: "list-remove"
            enabled: root.desktops > 1
            onTriggered: root.kwin("/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager",
                                   "removeDesktop", "(s)", [String(info.desktopIds[root.desktops - 1])])
        },
        PlasmaCore.Action {
            text: i18nc("@action:inmenu", "Configure Virtual Desktops…")
            icon.name: "configure"
            onTriggered: KCM.KCMLauncher.openSystemSettings("kcm_kwin_virtualdesktops")
        }
    ]

    fullRepresentation: Item {
        id: strip

        Layout.minimumWidth: dots.implicitWidth + root.tk.spaceM * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.fillHeight: true

        Row {
            id: dots

            anchors.centerIn: parent
            spacing: root.tk.spaceXS

            Repeater {
                model: root.slots

                Item {
                    id: slot

                    required property int index
                    readonly property var desktopId: index < root.desktops ? info.desktopIds[index] : undefined
                    readonly property bool active: index === root.currentIndex
                    readonly property bool busy: desktopId !== undefined && root.occupied[desktopId] === true
                    readonly property bool flagged: desktopId !== undefined && root.urgent[desktopId] === true

                    width: dot.width + root.tk.spaceS * 2
                    height: strip.height

                    Accessible.role: Accessible.Button
                    Accessible.name: info.desktopNames[index] ?? i18nc("@info:whatsthis", "Desktop %1", index + 1)

                    Rectangle {
                        id: dot

                        anchors.centerIn: parent
                        height: 6
                        width: slot.active ? 18 : 6
                        radius: 1
                        color: slot.flagged ? root.tk.accent
                             : slot.active ? root.tk.text
                             : slot.busy ? root.tk.textSecondary
                             : "transparent"
                        border.width: slot.active || slot.busy || slot.flagged ? 0 : 1
                        border.color: hover.containsMouse ? root.tk.textSecondary : root.tk.textDisabled

                        Behavior on width { NumberAnimation { duration: root.tk.animSmall; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: root.tk.animHover } }
                    }

                    MouseArea {
                        id: hover

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (!slot.active) root.activate(slot.index)
                    }
                }
            }
        }

        // Scroll: up goes back, down goes forward, one desktop per notch.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            property int acc: 0
            onWheel: wheel => {
                acc += wheel.angleDelta.y;
                while (Math.abs(acc) >= 120) {
                    const back = acc > 0;
                    acc -= back ? 120 : -120;
                    root.step(!back);
                }
            }
        }
    }
}
