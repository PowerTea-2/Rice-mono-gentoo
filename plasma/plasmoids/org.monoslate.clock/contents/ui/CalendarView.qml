pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.calendar as PlasmaCalendar

// Month calendar, as on the MONO SLATE dashboard. Today: solid square with a
// dark numeral. Other months' days: muted. Dots under a day: holiday
// (accent), event (white), minor item (grey). Click a day for its agenda
// below; the arrows, ←/→ keys or the wheel change month; clicking the title
// or Home returns to today. Events come from Plasma's calendar add-ons
// (Holidays, PIM, Astronomical), chosen in the widget's settings.
FocusScope {
    id: view

    required property Tokens tk
    required property date now

    // Month shown: `offset` months from today. Selected day: "" = today.
    property int offset: 0
    property string selectedKey: ""

    function reset() {
        offset = 0;
        selectedKey = "";
    }

    function key(d) {
        return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-"
            + String(d.getDate()).padStart(2, "0");
    }
    function fromKey(k) {
        const p = k.split("-");
        return new Date(+p[0], +p[1] - 1, +p[2]);
    }

    // A string, so the grid only rebuilds when the day changes, not every
    // minute with the clock.
    readonly property string todayKey: key(now)
    readonly property date first: {
        const t = fromKey(todayKey);
        return new Date(t.getFullYear(), t.getMonth() + offset, 1);
    }

    // Week starts on the configured day, else the region's (0 = Sunday).
    readonly property int weekStart: Plasmoid.configuration.firstDayOfWeek > -1
        ? Plasmoid.configuration.firstDayOfWeek
        : Qt.locale().firstDayOfWeek
    readonly property bool weekNumbers: Plasmoid.configuration.showWeekNumbers

    // 42 cells (6 weeks) from the week holding the 1st; a last week that is
    // all next month is dropped.
    readonly property var cells: {
        const lead = (first.getDay() - weekStart + 7) % 7;
        const out = [];
        for (let i = 0; i < 42; i++) {
            const d = new Date(first.getFullYear(), first.getMonth(), 1 - lead + i);
            out.push({
                key: key(d),
                date: d,
                day: d.getDate(),
                inMonth: d.getMonth() === first.getMonth(),
                today: key(d) === todayKey,
                weekend: d.getDay() === 0 || d.getDay() === 6,
            });
        }
        return out.slice(35).every(c => !c.inMonth) ? out.slice(0, 35) : out;
    }
    readonly property var weeks: {
        const out = [];
        for (let i = 0; i < cells.length; i += 7)
            out.push(cells.slice(i, i + 7));
        return out;
    }

    readonly property string activeKey: selectedKey || todayKey
    readonly property date activeDate: fromKey(activeKey)

    function select(cell) {
        selectedKey = cell.key === todayKey ? "" : cell.key;
        if (!cell.inMonth)
            offset += cell.date < first ? -1 : 1;
    }

    // ISO week number (what Plasma shows), counted from the row's Monday.
    function isoWeek(row) {
        const monday = row.find(c => c.date.getDay() === 1) || row[0];
        const t = new Date(monday.date.getFullYear(), monday.date.getMonth(), monday.date.getDate() + 3);
        const jan4 = new Date(t.getFullYear(), 0, 4);
        return 1 + Math.round(((t - jan4) / 86400000 - 3 + (jan4.getDay() + 6) % 7) / 7);
    }

    // ── Events ───────────────────────────────────────────────────────────
    PlasmaCalendar.EventPluginsManager {
        id: eventPlugins
        enabledPlugins: Plasmoid.configuration.enabledCalendarPlugins
    }

    // Loads the add-ons' events for six weeks around the month shown.
    PlasmaCalendar.Calendar {
        id: backend
        days: 7
        weeks: 6
        firstDayOfWeek: view.weekStart
        today: view.now
        Component.onCompleted: daysModel.setPluginsManager(eventPlugins)
    }
    function syncBackend() {
        const y = first.getFullYear(), m = first.getMonth() + 1;
        if (backend.year !== y || backend.month !== m)
            backend.goToYearAndMonth(y, m);
    }
    onFirstChanged: syncBackend()
    Component.onCompleted: syncBackend()

    // Add-ons answer asynchronously; re-read the days when they do.
    property int revision: 0
    Connections {
        target: backend.daysModel
        function onDataChanged() { view.revision++; }
        function onModelReset() { view.revision++; }
        function onAgendaUpdated() { view.revision++; }
    }

    // The section title Plasma gives holidays, in Plasma's own translation.
    readonly property string holidayType: i18ndc("plasmashellprivateplugin", "Agenda listview section title", "Holidays")
    readonly property var rank: ({ holiday: 0, observance: 1, event: 2 })

    // key → [{ title, allDay, start, time, kind }], for the days on screen.
    readonly property var dayMap: {
        revision;
        const model = backend.daysModel;
        const out = {};
        // The model remembers the last day asked for and can hand back a
        // stale list for it; ask for a day off the grid first.
        model.eventsForDate(new Date(1970, 0, 1, 12));
        for (const c of cells) {
            // Noon, so no time zone conversion can shift the day.
            const list = model.eventsForDate(new Date(c.date.getFullYear(), c.date.getMonth(), c.date.getDate(), 12)) || [];
            if (list.length === 0)
                continue;
            out[c.key] = list.map(ev => ({
                title: ev.title,
                allDay: ev.isAllDay,
                start: ev.startDateTime ? ev.startDateTime.getTime() : 0,
                time: ev.isAllDay || !ev.startDateTime ? "" : Qt.formatTime(ev.startDateTime, "HH:mm"),
                kind: ev.eventType === holidayType ? "holiday" : ev.isMinor ? "observance" : "event",
            })).sort((a, b) => (rank[a.kind] - rank[b.kind]) || (a.allDay === b.allDay ? a.start - b.start : a.allDay ? -1 : 1));
        }
        return out;
    }
    readonly property var agenda: dayMap[activeKey] || []
    // When the day is empty: the next day on screen that has something.
    readonly property var upcoming: {
        if (agenda.length > 0)
            return null;
        const next = Object.keys(dayMap).filter(k => k > activeKey).sort()[0];
        return next ? { key: next, items: dayMap[next] } : null;
    }

    // ── Layout ───────────────────────────────────────────────────────────
    readonly property int padding: tk.spaceL
    readonly property int cellW: 38
    readonly property int weekW: weekNumbers ? 24 : 0
    readonly property int gridW: cellW * 7 + weekW

    implicitWidth: gridW + padding * 2
    implicitHeight: body.implicitHeight + padding * 2

    focus: true
    Keys.onLeftPressed: offset--
    Keys.onRightPressed: offset++
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home) {
            reset();
            event.accepted = true;
        }
    }

    Column {
        id: body

        x: view.padding
        y: view.padding
        width: view.gridW
        spacing: view.tk.spaceS

        // Caption: MONTH YEAR (↺ once browsed away), arrows on the right.
        Item {
            width: parent.width
            height: 22

            Text {
                id: caption
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.locale().standaloneMonthName(view.first.getMonth(), Locale.LongFormat).toUpperCase()
                      + " " + view.first.getFullYear() + (view.offset !== 0 ? "  ↺" : "")
                color: captionMouse.containsMouse && view.offset !== 0 ? view.tk.textSecondary : view.tk.textMuted
                font.family: view.tk.mono
                font.pixelSize: view.tk.tiny
                font.letterSpacing: 1.4
                renderType: Text.NativeRendering

                MouseArea {
                    id: captionMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: view.offset !== 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: view.reset()
                }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: -6
                height: parent.height

                Repeater {
                    model: [{ label: "←", step: -1, name: i18n("Previous month") },
                            { label: "→", step: 1, name: i18n("Next month") }]

                    MouseArea {
                        id: arrow
                        required property var modelData

                        width: 24
                        height: 22
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.name
                        onClicked: view.offset += modelData.step

                        scale: pressed ? 0.96 : 1
                        Behavior on scale { NumberAnimation { duration: view.tk.animPress; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            radius: view.tk.radiusSmall
                            color: arrow.pressed ? view.tk.subtle : arrow.containsMouse ? view.tk.elevated : "transparent"
                            Behavior on color { ColorAnimation { duration: view.tk.animHover; easing.type: Easing.OutCubic } }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: arrow.modelData.label
                            color: view.tk.text
                            font.family: view.tk.mono
                            font.pixelSize: view.tk.small
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }

        // Weekday initials.
        Row {
            Item { width: view.weekW; height: 1 }
            Repeater {
                model: 7
                Text {
                    required property int index
                    width: view.cellW
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.locale().standaloneDayName((view.weekStart + index) % 7, Locale.NarrowFormat).toUpperCase()
                    color: view.tk.textMuted
                    font.family: view.tk.mono
                    font.pixelSize: view.tk.tiny
                    bottomPadding: 4
                    renderType: Text.NativeRendering
                }
            }
        }

        // Day grid, one row per week.
        Column {
            id: grid
            spacing: 2

            // The wheel steps months, one per notch.
            property int wheelAcc: 0
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    grid.wheelAcc += event.angleDelta.y;
                    while (Math.abs(grid.wheelAcc) >= 120) {
                        const step = grid.wheelAcc > 0 ? 1 : -1;
                        grid.wheelAcc -= step * 120;
                        view.offset -= step;
                    }
                }
            }

            Repeater {
                model: view.weeks

                Row {
                    id: week
                    required property var modelData

                    Text {
                        visible: view.weekNumbers
                        width: view.weekW
                        height: 30
                        verticalAlignment: Text.AlignTop
                        topPadding: 5
                        text: view.weekNumbers ? view.isoWeek(week.modelData) : ""
                        color: view.tk.textDisabled
                        font.family: view.tk.mono
                        font.pixelSize: view.tk.tiny
                        renderType: Text.NativeRendering
                    }

                    Repeater {
                        model: week.modelData

                        Item {
                            id: cell
                            required property var modelData

                            readonly property var items: view.dayMap[modelData.key] || []
                            readonly property bool selected: modelData.key === view.activeKey && !modelData.today

                            width: view.cellW
                            height: 30

                            Accessible.role: Accessible.Button
                            Accessible.name: Qt.locale().toString(modelData.date, Locale.LongFormat)

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 1
                                width: 22
                                height: 22
                                radius: view.tk.radiusSmall
                                color: cell.modelData.today ? view.tk.text
                                     : hover.containsMouse ? view.tk.subtle : "transparent"
                                border.width: cell.selected ? 1 : 0
                                border.color: view.tk.textSecondary
                                Behavior on color { ColorAnimation { duration: view.tk.animSmall } }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 1
                                height: 22
                                verticalAlignment: Text.AlignVCenter
                                text: cell.modelData.day
                                color: cell.modelData.today ? view.tk.background
                                     : !cell.modelData.inMonth ? view.tk.textDisabled
                                     : cell.modelData.weekend ? view.tk.textSecondary
                                     : view.tk.text
                                font.family: view.tk.mono
                                font.pixelSize: view.tk.small
                                font.weight: cell.modelData.today ? Font.Bold : Font.Normal
                                renderType: Text.NativeRendering
                            }

                            // Dot-matrix markers, one per kind present.
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 25
                                spacing: 2
                                opacity: cell.modelData.inMonth ? 1 : 0.4
                                Repeater {
                                    model: ["holiday", "event", "observance"].filter(k => cell.items.some(i => i.kind === k))
                                    Rectangle {
                                        required property string modelData
                                        width: 3
                                        height: 3
                                        radius: 1.5
                                        color: modelData === "holiday" ? view.tk.accent
                                             : modelData === "event" ? view.tk.text
                                             : view.tk.textMuted
                                    }
                                }
                            }

                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: view.select(cell.modelData)
                            }
                        }
                    }
                }
            }
        }

        // ── Agenda for the selected day ──────────────────────────────────
        Item { width: 1; height: view.tk.spaceXS }
        Rectangle {
            width: parent.width
            height: 1
            color: Qt.alpha(view.tk.border, 0.6)
        }
        Item { width: 1; height: view.tk.spaceXS }

        Text {
            text: (view.selectedKey === "" ? i18n("TODAY") + "  ·  " : "")
                  + Qt.formatDate(view.activeDate, "ddd d MMM").toUpperCase()
            color: view.tk.textMuted
            font.family: view.tk.mono
            font.pixelSize: view.tk.tiny
            font.letterSpacing: 1.4
            renderType: Text.NativeRendering
        }

        Repeater {
            model: view.agenda

            Item {
                id: row
                required property var modelData

                width: body.width
                implicitHeight: Math.max(titleText.implicitHeight + (sub.visible ? sub.implicitHeight : 0), 16)
                height: implicitHeight

                Rectangle {
                    width: 2
                    height: parent.height
                    radius: 1
                    color: row.modelData.kind === "holiday" ? view.tk.accent
                         : row.modelData.kind === "event" ? view.tk.text : view.tk.textMuted
                }
                Text {
                    x: 10
                    width: 46
                    topPadding: 2
                    text: row.modelData.allDay ? i18n("ALL DAY") : row.modelData.time
                    color: view.tk.textMuted
                    font.family: view.tk.mono
                    font.pixelSize: view.tk.tiny
                    renderType: Text.NativeRendering
                }
                Text {
                    id: titleText
                    x: 60
                    width: parent.width - 60
                    text: row.modelData.title
                    elide: Text.ElideRight
                    color: row.modelData.kind === "observance" ? view.tk.textSecondary : view.tk.text
                    font.family: view.tk.mono
                    font.pixelSize: view.tk.small
                    renderType: Text.NativeRendering
                }
                Text {
                    id: sub
                    anchors.top: titleText.bottom
                    x: 60
                    width: parent.width - 60
                    visible: row.modelData.kind === "holiday"
                    text: i18n("HOLIDAY")
                    color: view.tk.textMuted
                    font.family: view.tk.mono
                    font.pixelSize: view.tk.tiny
                    renderType: Text.NativeRendering
                }
            }
        }

        Text {
            visible: view.agenda.length === 0
            text: i18n("Nothing scheduled")
            color: view.tk.textSecondary
            font.family: view.tk.mono
            font.pixelSize: view.tk.small
            renderType: Text.NativeRendering
        }

        // When the day is empty, what's next this month view.
        Row {
            visible: view.upcoming !== null
            spacing: view.tk.spaceS

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: i18n("NEXT")
                color: view.tk.textMuted
                font.family: view.tk.mono
                font.pixelSize: view.tk.tiny
                font.letterSpacing: 1.4
                renderType: Text.NativeRendering
            }
            Text {
                readonly property var u: view.upcoming
                width: Math.min(implicitWidth, body.width - 40)
                text: u ? Qt.formatDate(view.fromKey(u.key), "ddd d MMM") + "  ·  " + u.items[0].title
                          + (u.items.length > 1 ? "  +" + (u.items.length - 1) : "") : ""
                elide: Text.ElideRight
                color: view.tk.text
                font.family: view.tk.mono
                font.pixelSize: view.tk.small
                renderType: Text.NativeRendering
            }
        }
    }
}
