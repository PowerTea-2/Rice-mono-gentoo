import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Unified dashboard / control center: header, section tabs, scrolling body.
// Window-agnostic (hosted by Dashboard.qml, previewable offscreen).
Rectangle {
    id: root

    property real progress: 1
    property real maxHeight: 900

    signal closeRequested()

    readonly property var titles: ({ overview: "OVERVIEW", audio: "AUDIO", network: "NETWORK", media: "MEDIA",
                                     power: "POWER", display: "DISPLAY", system: "SYSTEM" })
    readonly property Item currentSection: {
        switch (ShellState.dashboardSection) {
        case "audio": return audio;
        case "network": return network;
        case "media": return media;
        case "power": return power;
        case "display": return display;
        case "system": return system;
        default: return overview;
        }
    }

    // Deferred: the window must be mapped before it can take focus.
    // Called by the host on open: take focus, then cascade the cards in.
    function focusPanel() {
        Qt.callLater(() => {
            keys.forceActiveFocus();
            playCards();
        });
    }

    function playCards() {
        const col = currentSection && currentSection.children.length > 0 ? currentSection.children[0] : null;
        if (!col) return;
        cards.target = col;
        cards.play();
    }

    Stagger { id: cards }

    onCurrentSectionChanged: {
        body.contentY = 0;
        if (progress > 0) Qt.callLater(playCards);
    }

    width: Math.max(380, Config.dashboard.width)
    // header.y + header + tabs + body margins (top and bottom) + content.
    readonly property real fullHeight: Math.min(maxHeight, header.y + header.height + tabs.height + Theme.space.l * 2 + body.contentHeight)
    // Drops open from the bar: the clipped panel grows from ~half height as
    // it fades in, so content is revealed top-down rather than popping.
    height: fullHeight * (0.55 + 0.45 * progress)
    radius: Theme.radius
    color: Theme.alpha(Theme.color.surface, Math.min(1, Theme.panelOpacity + 0.08))
    border.width: Theme.hairline
    border.color: Theme.color.border
    clip: true

    // Entrance: fade + drop from the bar. Height changes between sections ease.
    opacity: Math.min(1, progress * 1.5)
    transform: Translate { y: (root.progress - 1) * 10 }
    // Section changes ease the height; the open/close reveal drives it directly.
    Behavior on height {
        enabled: root.progress >= 1
        NumberAnimation { duration: Motion.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveStandard }
    }

    // Keyboard: Esc closes, ←/→ or Ctrl+Tab switch sections, 1–7 jump.
    // Focused controls (sliders) get arrow keys first.
    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            const k = event.key;
            if (k === Qt.Key_Escape) root.closeRequested();
            else if (k === Qt.Key_Right || (k === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier))) ShellState.cycleDashboardSection(1);
            else if (k === Qt.Key_Left || (k === Qt.Key_Backtab && (event.modifiers & Qt.ControlModifier))) ShellState.cycleDashboardSection(-1);
            else if (k >= Qt.Key_1 && k < Qt.Key_1 + ShellState.dashboardSections.length) ShellState.dashboardSection = ShellState.dashboardSections[k - Qt.Key_1];
            else return;
            event.accepted = true;
        }
    }

    // ── Header ─────────────────────────────────────────────────────────────
    Item {
        id: header

        x: Theme.space.xl
        y: Theme.space.l
        width: parent.width - Theme.space.xl * 2
        height: 58

        SystemClock { id: clock; precision: SystemClock.Minutes }

        Txt {
            id: time
            role: "display"
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.pixelSize: 44
            font.weight: Font.Bold
        }

        // Day + date fill the space between the clock and the right-hand
        // block; the month shortens (DECEMBER → DEC) when it wouldn't fit.
        Column {
            id: dateCol
            anchors { left: time.right; leftMargin: Theme.space.l; right: info.left; rightMargin: Theme.space.m; verticalCenter: time.verticalCenter }
            spacing: 2
            Txt {
                width: parent.width
                elide: Text.ElideRight
                text: Qt.formatDateTime(clock.date, "dddd").toUpperCase()
                color: Theme.color.textSecondary
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.4
            }
            Txt {
                id: dateLine
                readonly property string full: Qt.formatDateTime(clock.date, "dd MMMM yyyy").toUpperCase()
                width: parent.width
                elide: Text.ElideRight
                text: fullMetrics.advanceWidth + 0.8 * full.length <= width ? full : Qt.formatDateTime(clock.date, "dd MMM yyyy").toUpperCase()
                font.pixelSize: Theme.size.small
                font.letterSpacing: 0.8
                TextMetrics { id: fullMetrics; font: dateLine.font; text: dateLine.full }
            }
        }

        Row {
            id: info
            anchors { right: parent.right; verticalCenter: time.verticalCenter }
            spacing: Theme.space.m

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Txt {
                    anchors.right: parent.right
                    text: "UP " + SystemInfo.formatUptime(SystemInfo.uptime).toUpperCase()
                    color: Theme.color.textSecondary
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.2
                }
                Txt {
                    anchors.right: parent.right
                    width: Math.min(implicitWidth, 140)
                    elide: Text.ElideRight
                    text: SystemInfo.hostname.toUpperCase()
                    color: Theme.color.textMuted
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.2
                }
            }

            Chip {
                id: gear
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: 28
                onClicked: ShellState.overlay = "settings"
                Glyph { text: Icons.settings; color: Theme.color.textSecondary }
            }
        }
    }

    // ── Tabs ───────────────────────────────────────────────────────────────
    Item {
        id: tabs

        anchors.top: header.bottom
        x: Theme.space.l
        width: parent.width - Theme.space.l * 2
        height: 34

        Row {
            id: tabRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Repeater {
                id: tabRepeater
                model: ShellState.dashboardSections

                Chip {
                    id: tab
                    required property string modelData
                    required property int index
                    readonly property bool current: ShellState.dashboardSection === modelData

                    implicitHeight: 26
                    padding: Theme.space.s + 1
                    onClicked: ShellState.dashboardSection = modelData

                    Txt {
                        text: root.titles[tab.modelData]
                        color: tab.current ? Theme.color.text : Theme.color.textMuted
                        font.pixelSize: Theme.size.tiny
                        font.letterSpacing: 1.0
                    }
                }
            }
        }

        // Sliding indicator under the current tab.
        Rectangle {
            readonly property Item target: tabRepeater.count > 0 ? tabRepeater.itemAt(ShellState.dashboardSections.indexOf(ShellState.dashboardSection)) : null
            anchors.bottom: parent.bottom
            x: target ? tabRow.x + target.x + target.padding : 0
            width: target ? target.width - target.padding * 2 : 0
            height: 2
            color: Theme.color.accent
            Behavior on x { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Theme.hairline
            color: Theme.color.border
            z: -1
        }
    }

    // ── Body ───────────────────────────────────────────────────────────────
    Flickable {
        id: body

        anchors { top: tabs.bottom; topMargin: Theme.space.l; bottom: parent.bottom; bottomMargin: Theme.space.l }
        x: Theme.space.l
        width: parent.width - Theme.space.l * 2
        contentWidth: width
        contentHeight: root.currentSection.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        // All sections stay instantiated (cheap; expensive polling is keyed on
        // the panel being open, not on the section), only the current is shown.
        Section { id: overview; name: "overview"; OverviewSection { width: body.width } }
        Section { id: audio; name: "audio"; AudioSection { width: body.width } }
        Section { id: network; name: "network"; NetworkSection { width: body.width; onFocusReleased: keys.forceActiveFocus() } }
        Section { id: media; name: "media"; MediaSection { width: body.width } }
        Section { id: power; name: "power"; PowerSection { width: body.width } }
        Section { id: display; name: "display"; DisplaySection { width: body.width } }
        Section { id: system; name: "system"; SystemSection { width: body.width } }
    }

    // Crossfade + short slide between sections. (Inline components can't see
    // this file's ids, so it sizes from its parent.)
    component Section: Item {
        property string name
        readonly property bool shown: ShellState.dashboardSection === name
        width: parent ? parent.width : 0
        implicitHeight: childrenRect.height
        // Slides in the direction of travel: moving right, the old section
        // exits left and the new one enters from the right (and vice versa).
        readonly property int myIndex: ShellState.dashboardSections.indexOf(name)
        readonly property int curIndex: ShellState.dashboardSections.indexOf(ShellState.dashboardSection)
        opacity: shown ? 1 : 0
        visible: opacity > 0
        x: shown ? 0 : (myIndex < curIndex ? -28 : 28)
        Behavior on opacity { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
        Behavior on x { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
    }
}
