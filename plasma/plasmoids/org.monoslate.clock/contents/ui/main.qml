pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.plasma.clock
import org.kde.kirigami as Kirigami

// MONO SLATE clock, as in the bar: dot-matrix time, a hairline, then a short
// upper-case date. Click for the month calendar (holidays come from the
// Holidays add-on; pick the region in this widget's settings).
PlasmoidItem {
    id: root

    readonly property Tokens tk: Tokens {}
    readonly property date now: clock.dateTime

    Clock {
        id: clock
        // No time zone: follows the system one. Updates on the minute.
    }

    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: !Plasmoid.configuration.pin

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

    fullRepresentation: PlasmaExtras.Representation {
        id: popup

        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        Kirigami.Theme.inherit: false

        Layout.minimumWidth: Kirigami.Units.gridUnit * 22
        Layout.maximumWidth: Kirigami.Units.gridUnit * 80
        Layout.minimumHeight: Kirigami.Units.gridUnit * 25
        Layout.maximumHeight: Kirigami.Units.gridUnit * 40

        collapseMarginsHint: true

        // The month view brings its own heading.
        header: Item {}

        PlasmaCalendar.EventPluginsManager {
            id: eventPlugins
            enabledPlugins: Plasmoid.configuration.enabledCalendarPlugins
        }

        Connections {
            target: root
            // Open on today, not where the calendar was left.
            function onExpandedChanged() {
                monthView.resetToToday();
            }
        }

        PlasmaCalendar.MonthView {
            id: monthView

            anchors {
                fill: parent
                leftMargin: Kirigami.Units.smallSpacing
                rightMargin: Kirigami.Units.smallSpacing
                bottomMargin: Kirigami.Units.smallSpacing
            }

            borderOpacity: 0.25
            eventPluginsManager: eventPlugins
            today: root.now
            firstDayOfWeek: Plasmoid.configuration.firstDayOfWeek > -1
                ? Plasmoid.configuration.firstDayOfWeek
                : Qt.locale().firstDayOfWeek
            showWeekNumbers: Plasmoid.configuration.showWeekNumbers

            // Heading with the pin and configure buttons, as in the stock clock.
            showDigitalClockHeader: true
            digitalClock: Plasmoid
        }
    }
}
