import QtQuick
import Quickshell
import qs.core
import qs.components

// Month calendar. Today: solid square with dark numeral. Other months'
// days: muted. ←/→ change month; clicking the title returns to today.
Card {
    id: card

    // Month being shown (first of month); `offset` months from today.
    property int offset: 0
    readonly property int weekStart: Config.dashboard.weekStart === 0 ? 0 : 1   // 0 Sun, 1 Mon

    SystemClock { id: clock; precision: SystemClock.Hours }

    readonly property date today: clock.date
    readonly property date first: new Date(today.getFullYear(), today.getMonth() + offset, 1)

    // 42 cells (6 weeks) starting at the week that contains the 1st.
    readonly property var cells: {
        const lead = (first.getDay() - weekStart + 7) % 7;
        const start = new Date(first.getFullYear(), first.getMonth(), 1 - lead);
        const out = [];
        for (let i = 0; i < 42; i++) {
            const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
            out.push({
                day: d.getDate(),
                inMonth: d.getMonth() === first.getMonth(),
                today: d.toDateString() === today.toDateString(),
                weekend: d.getDay() === 0 || d.getDay() === 6,
            });
        }
        // Drop a trailing week that's entirely next month.
        return out.slice(35).every(c => !c.inMonth) ? out.slice(0, 35) : out;
    }

    readonly property var weekdays: {
        const names = ["S", "M", "T", "W", "T", "F", "S"];
        return names.slice(weekStart).concat(names.slice(0, weekStart));
    }

    // "\u21BA" after the title: you've browsed away; click the title for today.
    title: Qt.formatDate(first, "MMMM yyyy").toUpperCase() + (offset !== 0 ? "  \u21BA" : "")

    // Title / trailing area doubles as navigation.
    MouseArea {
        parent: card
        x: card.padding; y: card.padding
        width: card.width - card.padding * 2 - 64
        height: 14
        cursorShape: card.offset !== 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: card.offset = 0
    }
    Row {
        parent: card
        anchors { right: parent.right; top: parent.top; rightMargin: card.padding - 4; topMargin: card.padding - 6 }
        spacing: 0
        Chip { implicitHeight: 22; padding: 6; onClicked: card.offset--; Txt { text: "←"; font.pixelSize: Theme.size.small } }
        Chip { implicitHeight: 22; padding: 6; onClicked: card.offset++; Txt { text: "→"; font.pixelSize: Theme.size.small } }
    }

    Grid {
        id: grid
        width: parent.width
        columns: 7
        rowSpacing: 2
        readonly property real cell: width / 7

        Repeater {
            model: card.weekdays
            Txt {
                required property string modelData
                width: grid.cell
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                bottomPadding: 4
            }
        }

        Repeater {
            model: card.cells
            Item {
                id: c
                required property var modelData
                width: grid.cell
                height: 24

                Rectangle {
                    anchors.centerIn: parent
                    width: 22; height: 22
                    radius: Theme.radiusSmall
                    visible: c.modelData.today
                    color: Theme.color.text
                }
                Txt {
                    anchors.centerIn: parent
                    text: c.modelData.day
                    font.pixelSize: Theme.size.small
                    color: c.modelData.today ? Theme.color.background
                         : !c.modelData.inMonth ? Theme.color.textDisabled
                         : c.modelData.weekend ? Theme.color.textSecondary
                         : Theme.color.text
                    font.weight: c.modelData.today ? Font.Bold : Font.Normal
                }
            }
        }
    }
}
