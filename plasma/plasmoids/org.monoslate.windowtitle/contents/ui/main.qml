pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager

// Class + title of the active window, as in the bar: a small upper-case mono
// class name, then the title in the UI font. Only for windows on this screen;
// empty (zero width) when the desktop has focus.
PlasmoidItem {
    id: root

    readonly property Tokens tk: Tokens {}

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
        screenGeometry: Plasmoid.containment.screenGeometry
        filterByScreen: true
        filterByVirtualDesktop: false
        filterByActivity: false
    }

    // Bumped whenever the active task or its data changes; bindings below
    // read it so they re-evaluate (QModelIndex data isn't notifiable).
    property int revision: 0
    Connections {
        target: tasks
        function onActiveTaskChanged() { root.revision++; }
        function onDataChanged() { root.revision++; }
        function onModelReset() { root.revision++; }
    }

    function role(r) {
        revision; // dependency
        const idx = tasks.activeTask;
        return idx.valid ? tasks.data(idx, r) : undefined;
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
