import QtQuick
import qs.core
import qs.components

// Settings row: label + optional description on the left, a control on the
// right (or below, for wide controls). Pick the control with `kind`:
//   "switch"  checked / toggled()
//   "range"   value, from, to, step, unit, decimals / changed(v)
//   "choice"  options [{ label, value }], current / chose(value)
//   "text"    text, placeholder, valid / committed(text)
//   "custom"  put any item in `custom`
Item {
    id: row

    property string label
    property string description: ""
    property string kind: "switch"

    // switch
    property bool checked: false
    signal toggled()

    // range
    property real value: 0
    property real from: 0
    property real to: 1
    property real step: 0.05
    property string unit: ""
    property int decimals: 0
    signal changed(real v)

    // choice
    property var options: []
    property var current
    signal chose(var v)

    // text
    property string text: ""
    property string placeholder: ""
    property bool valid: true
    signal committed(string text)

    // custom
    default property alias custom: customSlot.data

    readonly property bool wide: kind === "choice" || kind === "text" || kind === "custom"

    width: parent ? parent.width : 400
    implicitHeight: Math.max(labels.implicitHeight, wide ? 0 : 28) + (wide ? control.implicitHeight + Theme.space.s : 0) + Theme.space.l

    Column {
        id: labels
        width: row.wide ? parent.width : parent.width - 220 - Theme.space.l
        spacing: 2

        Txt {
            width: parent.width
            role: "sans"
            text: row.label
            font.pixelSize: Theme.size.label
        }
        Txt {
            width: parent.width
            visible: text !== ""
            role: "sans"
            text: row.description
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.small
            wrapMode: Text.WordWrap
        }
    }

    Item {
        id: control

        anchors.right: parent.right
        y: row.wide ? labels.implicitHeight + Theme.space.s : Math.max(0, (labels.implicitHeight - implicitHeight) / 2)
        width: row.wide ? parent.width : 220
        implicitHeight: row.kind === "switch" ? 22
                      : row.kind === "range" ? 22
                      : row.kind === "choice" ? 30
                      : row.kind === "text" ? 30
                      : customSlot.childrenRect.height

        // ── switch ─────────────────────────────────────────────────────────
        Rectangle {
            visible: row.kind === "switch"
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 40; height: 20
            radius: Theme.radiusSmall
            color: row.checked ? Theme.color.text : Theme.color.subtle
            border.width: activeFocus ? 1 : Theme.hairline
            border.color: activeFocus ? Theme.color.accent : Theme.color.border
            activeFocusOnTab: visible
            Keys.onSpacePressed: row.toggled()
            Keys.onReturnPressed: row.toggled()
            Behavior on color { ColorAnimation { duration: Motion.hover } }

            Rectangle {
                width: 14; height: 14
                radius: 2
                anchors.verticalCenter: parent.verticalCenter
                x: row.checked ? parent.width - width - 3 : 3
                color: row.checked ? Theme.color.background : Theme.color.textMuted
                Behavior on x { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
            }

            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: row.toggled() }
        }

        // ── range ──────────────────────────────────────────────────────────
        Row {
            visible: row.kind === "range"
            anchors.fill: parent
            spacing: Theme.space.m

            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 64 - parent.spacing
                step: row.step / Math.max(1e-9, row.to - row.from)
                value: (row.value - row.from) / Math.max(1e-9, row.to - row.from)
                onMoved: v => {
                    const raw = row.from + v * (row.to - row.from);
                    const snapped = Math.round(raw / row.step) * row.step;
                    row.changed(Number(snapped.toFixed(Math.max(row.decimals, 4))));
                }
            }

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                width: 64
                horizontalAlignment: Text.AlignRight
                text: Number(row.value).toFixed(row.decimals) + row.unit
                font.pixelSize: Theme.size.small
            }
        }

        // ── choice ─────────────────────────────────────────────────────────
        Row {
            visible: row.kind === "choice"
            spacing: Theme.space.s

            Repeater {
                model: row.kind === "choice" ? row.options : []

                Chip {
                    id: opt
                    required property var modelData
                    implicitHeight: 28
                    highlighted: row.current === modelData.value
                    onClicked: row.chose(modelData.value)
                    Txt {
                        text: opt.modelData.label
                        color: opt.highlighted ? Theme.color.text : Theme.color.textSecondary
                        font.pixelSize: Theme.size.small
                    }
                }
            }
        }

        // ── text ───────────────────────────────────────────────────────────
        Rectangle {
            visible: row.kind === "text"
            anchors.fill: parent
            radius: Theme.radiusSmall
            color: Theme.color.background
            border.width: Theme.hairline
            border.color: input.activeFocus ? Theme.color.borderStrong : !row.valid ? Theme.color.warning : Theme.color.border

            TextInput {
                id: input
                anchors { fill: parent; leftMargin: Theme.space.m; rightMargin: Theme.space.m }
                verticalAlignment: TextInput.AlignVCenter
                text: row.text
                color: Theme.color.text
                selectionColor: Theme.color.borderStrong
                font.family: Theme.font.mono
                font.pixelSize: Theme.size.body
                clip: true
                activeFocusOnTab: row.kind === "text"
                onEditingFinished: if (text !== row.text) row.committed(text)
                Keys.onEscapePressed: event => { text = row.text; focus = false; event.accepted = true; }
            }

            Txt {
                anchors { fill: parent; leftMargin: Theme.space.m }
                visible: input.text === "" && !input.activeFocus
                text: row.placeholder
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.body
            }
        }

        Item {
            id: customSlot
            visible: row.kind === "custom"
            width: parent.width
            height: childrenRect.height
        }
    }
}
