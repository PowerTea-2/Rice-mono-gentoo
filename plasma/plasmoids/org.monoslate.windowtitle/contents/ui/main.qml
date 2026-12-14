pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager

// Class + title of the active window, as in the bar: a small upper-case mono
// class name, then the title in the UI font. Only for windows on this screen
// and desktop. While a panel popup or the desktop has focus, the last window
// stays shown, as long as it's still open, here and not minimised; otherwise
// the widget is empty (zero width).
PlasmoidItem {
    id: root

    readonly property Tokens tk: Tokens {}

    TaskManager.VirtualDesktopInfo {
        id: desktops
    }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
        screenGeometry: Plasmoid.containment.screenGeometry
        filterByScreen: true
        virtualDesktop: desktops.currentDesktop
        filterByVirtualDesktop: true
        filterByActivity: false
        filterMinimized: true
    }

    // The window shown: the active one, else the last one that was.
    property string heldKey: ""
    property int shownRow: -1
    // Bumped on every refresh; bindings below read it so they re-evaluate
    // (QModelIndex data isn't notifiable).
    property int revision: 0

    function winKey(row) {
        return String(tasks.data(tasks.index(row, 0), TaskManager.AbstractTasksModel.WinIdList) ?? "");
    }
    function refresh() {
        const active = tasks.activeTask;
        if (active.valid) {
            shownRow = active.row;
            heldKey = winKey(shownRow);
        } else {
            shownRow = -1;
            for (let i = 0; heldKey !== "" && i < tasks.count; i++) {
                if (winKey(i) === heldKey) {
                    shownRow = i;
                    break;
                }
            }
            if (shownRow < 0)
                heldKey = "";
        }
        revision++;
    }
    Connections {
        target: tasks
        function onActiveTaskChanged() { root.refresh(); }
        function onDataChanged() { root.refresh(); }
        function onRowsInserted() { root.refresh(); }
        function onRowsRemoved() { root.refresh(); }
        function onModelReset() { root.refresh(); }
        function onLayoutChanged() { root.refresh(); }
    }
    Component.onCompleted: refresh()

    function role(r) {
        revision; // dependency
        return shownRow >= 0 && shownRow < tasks.count ? tasks.data(tasks.index(shownRow, 0), r) : undefined;
    }

    readonly property string title: role(Qt.DisplayRole) ?? ""
    readonly property string rawClass: role(TaskManager.AbstractTasksModel.AppId) || role(TaskManager.AbstractTasksModel.AppName) || ""
    // Reverse-DNS app ids read better as their last part
    // (org.kde.konsole → KONSOLE, com.mitchellh.ghostty → GHOSTTY).
    readonly property string appClass: /^[\w-]+(\.[\w-]+)+$/.test(rawClass) ? rawClass.slice(rawClass.lastIndexOf(".") + 1) : rawClass
    // Identifies the window itself, so retitling doesn't count as a switch.
    readonly property string windowKey: String(role(TaskManager.AbstractTasksModel.WinIdList) ?? "")

    preferredRepresentation: fullRepresentation
    toolTipMainText: title
    toolTipSubText: ""

    fullRepresentation: Item {
        id: view

        readonly property int maxWidth: Plasmoid.configuration.maxWidth
        readonly property bool hasClass: Plasmoid.configuration.showClass && root.appClass !== "" && root.title !== ""
        // Widths come from implicit sizes only, so elision never feeds back
        // into the panel layout.
        readonly property real classWidth: hasClass ? Math.min(Math.ceil(clsMetrics.advanceWidth), 160) : 0
        readonly property real gap: hasClass ? root.tk.spaceM : 0
        readonly property real titleWidth: Math.max(0, Math.min(ttl.implicitWidth, maxWidth - classWidth - gap))
        readonly property real contentWidth: root.title === "" ? 0 : Math.ceil(classWidth + gap + titleWidth)

        Layout.minimumWidth: 0
        Layout.preferredWidth: contentWidth
        Layout.maximumWidth: contentWidth
        Layout.fillHeight: true

        // Crossfade in when focus moves to another window.
        Connections {
            target: root
            function onWindowKeyChanged() {
                if (root.tk.animSmall > 0 && root.windowKey !== "")
                    swap.restart();
            }
        }
        SequentialAnimation {
            id: swap
            PropertyAction { target: view; property: "opacity"; value: 0.25 }
            NumberAnimation { target: view; property: "opacity"; to: 1; duration: root.tk.animSmall; easing.type: Easing.OutCubic }
        }

        Text {
            id: cls

            anchors.verticalCenter: parent.verticalCenter
            width: view.classWidth
            visible: view.hasClass
            text: root.appClass.toUpperCase()
            color: root.tk.textMuted
            font.family: root.tk.mono
            font.pixelSize: root.tk.tiny
            font.letterSpacing: 1.2
            elide: Text.ElideRight
            renderType: Text.NativeRendering

            // Measured separately: a hidden, zero-width Text may not re-layout.
            TextMetrics {
                id: clsMetrics
                font: cls.font
                text: cls.text
            }
        }

        Text {
            id: ttl

            anchors.verticalCenter: parent.verticalCenter
            x: view.classWidth + view.gap
            width: view.titleWidth
            text: root.title
            color: root.tk.textSecondary
            font.family: root.tk.sans
            font.pixelSize: root.tk.body
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }
    }
}
