import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Month calendar. Today: solid square with dark numeral. Other months'
// days: muted. Dots under a day: public holiday (accent), your events
// (white), observances (grey). Click a day for its agenda below;
// ←/→ change month; clicking the title returns to today.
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
                key: Events.key(d),
                date: d,
                day: d.getDate(),
                inMonth: d.getMonth() === first.getMonth(),
                today: d.toDateString() === today.toDateString(),
                weekend: d.getDay() === 0 || d.getDay() === 6,
            });
        }
        // Drop a trailing week that's entirely next month.
        return out.slice(35).every(c => !c.inMonth) ? out.slice(0, 35) : out;
    }

    // Selected day ("" = today).
    property string selectedKey: ""
    readonly property string todayKey: Events.key(today)
    readonly property string activeKey: selectedKey || todayKey
    readonly property date activeDate: {
        const p = activeKey.split("-");
        return new Date(+p[0], +p[1] - 1, +p[2]);
    }

    // Events for the visible weeks plus the selected day.
    readonly property var dayMap: {
        Events.revision;
        const a = cells[0].date, b = cells[cells.length - 1].date;
        const lo = activeDate < a ? activeDate : a;
        const hi = activeDate > b ? activeDate : b;
        return Events.range(lo, new Date(hi.getFullYear(), hi.getMonth(), hi.getDate() + 1));
    }
    readonly property var agenda: dayMap[activeKey] || []
    readonly property var upcoming: {
        Events.revision;
        return agenda.length === 0 ? Events.next(activeDate, 60) : null;
    }

    function select(cell) {
        selectedKey = cell.key === todayKey ? "" : cell.key;
        if (!cell.inMonth) offset += cell.date < first ? -1 : 1;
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
        onClicked: { card.offset = 0; card.selectedKey = ""; }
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
                height: 30

                readonly property var items: card.dayMap[c.modelData.key] || []
                readonly property bool selected: c.modelData.key === card.activeKey && !c.modelData.today

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 1
                    width: 22; height: 22
                    radius: Theme.radiusSmall
                    color: c.modelData.today ? Theme.color.text
                         : hover.containsMouse ? Theme.color.subtle : "transparent"
                    border.width: c.selected ? Theme.hairline : 0
                    border.color: Theme.color.textSecondary
                    Behavior on color { ColorAnimation { duration: Motion.small } }
                }
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 1 + (22 - height) / 2
                    text: c.modelData.day
                    font.pixelSize: Theme.size.small
                    color: c.modelData.today ? Theme.color.background
                         : !c.modelData.inMonth ? Theme.color.textDisabled
                         : c.modelData.weekend ? Theme.color.textSecondary
                         : Theme.color.text
                    font.weight: c.modelData.today ? Font.Bold : Font.Normal
                }

                // Dot-matrix markers, one per kind present.
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 25
                    spacing: 2
                    opacity: c.modelData.inMonth ? 1 : 0.4
                    Repeater {
                        model: ["holiday", "event", "observance"].filter(k => c.items.some(i => i.kind === k))
                        Rectangle {
                            required property string modelData
                            width: 3; height: 3; radius: 1.5
                            color: modelData === "holiday" ? Theme.color.accent
                                 : modelData === "event" ? Theme.color.text
                                 : Theme.color.textMuted
                        }
                    }
                }

                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.select(c.modelData)
                }
            }
        }
    }

    // ── Agenda for the selected day ────────────────────────────────────
    Rectangle { width: parent.width; height: Theme.hairline; color: Theme.alpha(Theme.color.border, 0.6) }

    Column {
        id: agendaCol
        width: parent.width
        spacing: Theme.space.s

        Txt {
            text: (card.selectedKey === "" ? "TODAY  ·  " : "") + Qt.formatDate(card.activeDate, "ddd d MMM").toUpperCase()
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.4
        }

        Repeater {
            model: card.agenda
            AgendaRow { required property var modelData; item: modelData; width: agendaCol.width }
        }

        Txt {
            visible: card.agenda.length === 0
            text: "Nothing scheduled"
            color: Theme.color.textSecondary
            font.pixelSize: Theme.size.small
        }

        // When the day is empty, what's next (within two months).
        Row {
            visible: card.upcoming !== null
            spacing: Theme.space.s
            Txt {
                text: "NEXT"
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.4
                anchors.verticalCenter: parent.verticalCenter
            }
            Txt {
                readonly property var u: card.upcoming
                text: u ? Qt.formatDate(new Date(u.key + "T12:00:00"), "ddd d MMM") + "  ·  " + u.items[0].title
                          + (u.items.length > 1 ? "  +" + (u.items.length - 1) : "") : ""
                font.pixelSize: Theme.size.small
                elide: Text.ElideRight
                width: Math.min(implicitWidth, agendaCol.width - 40)
            }
        }
    }

    component AgendaRow: Item {
        id: ar
        property var item
        implicitHeight: Math.max(titleTxt.implicitHeight + (sub.visible ? sub.implicitHeight : 0), 16)

        Rectangle {
            id: bar
            width: 2; height: parent.height
            radius: 1
            color: ar.item.kind === "holiday" ? Theme.color.accent
                 : ar.item.kind === "event" ? Theme.color.text : Theme.color.textMuted
        }
        Txt {
            id: timeTxt
            x: 10; width: 46
            text: ar.item.allDay ? "ALL DAY" : ar.item.time
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            topPadding: 2
        }
        Txt {
            id: titleTxt
            x: 60; width: parent.width - 60
            text: ar.item.title
            elide: Text.ElideRight
            font.pixelSize: Theme.size.small
            color: ar.item.kind === "observance" ? Theme.color.textSecondary : Theme.color.text
        }
        Txt {
            id: sub
            x: 60; width: parent.width - 60
            anchors.top: titleTxt.bottom
            readonly property string info: ar.item.kind === "holiday" ? "PUBLIC HOLIDAY"
                                          : [ar.item.calendar.toUpperCase(), ar.item.location].filter(x => x).join("  ·  ")
            visible: info !== ""
            text: info
            elide: Text.ElideRight
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
        }
    }
}
