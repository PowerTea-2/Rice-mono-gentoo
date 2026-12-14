import QtQuick

// Stand-in for PlasmaCalendar.MonthView: a plain month grid, enough to check
// the popup lays out. The real one is Plasma's.
Item {
    id: view
    property real borderOpacity
    property var eventPluginsManager
    property date today
    property int firstDayOfWeek
    property bool showWeekNumbers
    property bool showDigitalClockHeader
    property var digitalClock
    property var eventButton
    property int resets: 0
    function resetToToday() { resets++; }

    Text {
        id: title
        x: 12; y: 10
        text: Qt.formatDate(view.today, "MMMM yyyy")
        color: "#eeeeee"; font.pixelSize: 16; font.family: "Noto Sans"
    }
    Grid {
        anchors { top: title.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter }
        columns: 7; spacing: 1
        Repeater {
            model: 35
            Rectangle {
                required property int index
                readonly property int day: index - 1
                width: (view.width - 30) / 7; height: width * 0.8
                color: day + 1 === view.today.getDate() ? "#2a2a2a" : "transparent"
                border.color: Qt.rgba(1, 1, 1, view.borderOpacity * 0.3)
                Text {
                    anchors.centerIn: parent
                    text: parent.day >= 0 && parent.day < 31 ? parent.day + 1 : ""
                    color: "#a0a0a0"; font.pixelSize: 12; font.family: "Noto Sans"
                }
            }
        }
    }
}
