pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.clock

// MONO SLATE clock, as in the bar: dot-matrix time, a hairline, then a short
// upper-case date. Click for the month calendar (CalendarView.qml; holidays
// come from the Holidays add-on, region in this widget's settings).
PlasmoidItem {
    id: root

    readonly property Tokens tk: Tokens {}
    readonly property date now: clock.dateTime

    Clock {
        id: clock
        // No time zone: follows the system one. Updates on the minute.
    }

    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: true

    toolTipMainText: Qt.locale().toString(now, "dddd")
    toolTipSubText: Qt.locale().toString(now, Qt.locale().dateFormat(Locale.LongFormat))

    compactRepresentation: MouseArea {
        id: chip

        property bool wasExpanded: false
        readonly property bool lit: containsMouse || root.expanded

        Layout.minimumWidth: row.implicitWidth + root.tk.spaceM * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.fillHeight: true

        hoverEnabled: true
        activeFocusOnTab: true
        acceptedButtons: Qt.LeftButton

        Accessible.name: Plasmoid.title
        Accessible.description: root.toolTipSubText + " " + time.text
        Accessible.role: Accessible.Button

        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded
        Keys.onPressed: event => {
            if ([Qt.Key_Space, Qt.Key_Enter, Qt.Key_Return, Qt.Key_Select].includes(event.key)) {
                root.expanded = !root.expanded;
                event.accepted = true;
            }
        }

        // Press feedback: a slight sink while held.
        scale: pressed ? 0.96 : 1
        Behavior on scale { NumberAnimation { duration: root.tk.animPress; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: Math.min(parent.height, 24)
            radius: root.tk.radiusSmall
            color: chip.pressed ? root.tk.subtle : chip.lit ? root.tk.elevated : "transparent"
            border.width: chip.activeFocus ? 1 : 0
            border.color: root.tk.borderStrong
            Behavior on color { ColorAnimation { duration: root.tk.animHover; easing.type: Easing.OutCubic } }
        }

        Row {
            id: row

            anchors.centerIn: parent
            spacing: root.tk.spaceM

            Text {
                id: time
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(root.now, Plasmoid.configuration.timeFormat)
                color: root.tk.text
                font.family: root.tk.display
                font.pixelSize: root.tk.displaySize
                font.weight: Font.Bold
                renderType: Text.NativeRendering
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: Plasmoid.configuration.showDate
                width: 1
                height: root.tk.body
                color: root.tk.border
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: Plasmoid.configuration.showDate
                text: Qt.formatDateTime(root.now, Plasmoid.configuration.dateFormat).toUpperCase()
                color: root.tk.textSecondary
                font.family: root.tk.mono
                font.pixelSize: root.tk.small
                font.letterSpacing: 1.0
                renderType: Text.NativeRendering
            }
        }
    }

    fullRepresentation: CalendarView {
        id: calendar

        tk: root.tk
        now: root.now

        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.maximumWidth: implicitWidth
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight
        Layout.maximumHeight: implicitHeight

        // Open on today, not where the calendar was left.
        Connections {
            target: root
            function onExpandedChanged() {
                if (root.expanded)
                    calendar.reset();
            }
        }
    }
}
