import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// One result row: icon · name · detail. Selection is drawn by the list's
// highlight; this item only tints its text.
Item {
    id: root

    required property var modelData
    required property int index
    property bool selected: false

    signal hovered()
    signal activated()

    implicitHeight: 44

    // Staggered entrance (set by the list when the launcher just opened).
    property int enterDelay: -1
    transform: Translate { id: shift }
    Component.onCompleted: {
        if (enterDelay < 0 || !Motion.enabled) return;
        opacity = 0;
        shift.y = 8;
        enterAnim.start();
    }
    SequentialAnimation {
        id: enterAnim
        PauseAnimation { duration: Math.max(0, root.enterDelay) }
        ParallelAnimation {
            NumberAnimation { target: root; property: "opacity"; to: 1; duration: Motion.small; easing.type: Easing.OutCubic }
            NumberAnimation { target: shift; property: "y"; to: 0; duration: Motion.small; easing.type: Easing.OutCubic }
        }
    }

    // Leading visual: app icon, or a dot-matrix glyph for calc/command rows.
    Item {
        id: lead

        anchors { left: parent.left; leftMargin: Theme.space.l; verticalCenter: parent.verticalCenter }
        width: 24
        height: 24

        // Clipboard image: decoded thumbnail (requested lazily per row).
        Image {
            anchors.fill: parent
            visible: root.modelData.kind === "clip" && root.modelData.image && status === Image.Ready
            source: root.modelData.kind === "clip" && root.modelData.image ? (Clipboard.thumbs[root.modelData.id] || "") : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(48, 48)
            asynchronous: true
            Component.onCompleted: if (root.modelData.kind === "clip" && root.modelData.image) Clipboard.requestThumb(root.modelData)
        }

        IconImage {
            anchors.fill: parent
            visible: root.modelData.kind === "app"
            // Synchronous on purpose: the icon provider is main-thread only.
            source: visible ? Quickshell.iconPath(root.modelData.icon, "application-x-executable") : ""
            implicitSize: 24
        }

        Glyph {
            anchors.centerIn: parent
            visible: root.modelData.kind === "clip" && !(root.modelData.image && Clipboard.thumbs[root.modelData.id])
            text: root.modelData.image ? Icons.image : root.modelData.link ? Icons.link : Icons.clipboard
            color: root.selected ? Theme.color.text : Theme.color.textMuted
            font.pixelSize: Theme.size.title
        }

        Glyph {
            anchors.centerIn: parent
            visible: root.modelData.kind === "action" || root.modelData.kind === "web"
            text: root.modelData.kind === "web" ? Icons.web : root.modelData.glyph ?? ""
            color: root.selected ? Theme.color.text : Theme.color.textMuted
            font.pixelSize: Theme.size.title
        }

        Txt {
            anchors.centerIn: parent
            visible: root.modelData.kind === "calc" || root.modelData.kind === "command"
            text: root.modelData.kind === "calc" ? "=" : ">"
            font.pixelSize: Theme.size.title
            font.weight: Font.Medium
            color: root.selected ? Theme.color.accent : Theme.color.textSecondary
        }
    }

    Column {
        anchors {
            left: lead.right; leftMargin: Theme.space.l
            right: parent.right; rightMargin: Theme.space.l
            verticalCenter: parent.verticalCenter
        }
        spacing: 1

        Txt {
            width: parent.width
            role: root.modelData.kind === "app" || root.modelData.kind === "clip" || root.modelData.kind === "action" ? "sans" : "mono"
            text: root.modelData.name
            font.pixelSize: root.modelData.kind === "calc" ? Theme.size.title : Theme.size.label
            color: root.selected ? Theme.color.text : Theme.color.textSecondary
        }

        Txt {
            width: parent.width
            visible: text !== ""
            role: root.modelData.kind === "app" ? "sans" : "mono"
            text: root.modelData.detail
            font.pixelSize: Theme.size.small
            color: Theme.color.textMuted
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // Only real pointer movement selects, so a list that shifts under a
        // stationary cursor doesn't steal the keyboard selection.
        onPositionChanged: root.hovered()
        onClicked: root.activated()
    }
}
