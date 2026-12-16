import QtQuick

// MONO SLATE login (SDDM): the hyprlock design (dotfiles/hypr/hyprlock.conf)
// on the login screen. Sleeping Dot, Doto clock, date, a dot-matrix row
// (host · session · keyboard layout), the user in red, the password field,
// branding.
//
//   ↵      log in            ↑ ↓   session (Plasma, Hyprland, …)
//   Tab    next user         click the session or the layout to change it
//   Restart and Shut down (bottom right) ask for a second click.
//
// SDDM sets sddm, userModel, sessionModel, keyboard and config. Pure QtQuick:
// the greeter has no Plasma libraries.
//
// Test: sddm-greeter-qt6 --test-mode --theme <this directory>
Rectangle {
    id: root

    readonly property Tokens tk: Tokens {}

    color: tk.background

    // ── Fonts copied in by plasma/sddm.sh (see theme.conf) ───────────────
    readonly property var bundled: String(config.stringValue("fonts")).split(" ").filter(f => f !== "")
    FontLoader { source: root.bundled.indexOf("display") >= 0 ? "fonts/display.ttf" : "" }
    FontLoader { source: root.bundled.indexOf("mono") >= 0 ? "fonts/mono.ttf" : "" }
    FontLoader { source: root.bundled.indexOf("mono-bold") >= 0 ? "fonts/mono-bold.ttf" : "" }
    FontLoader { source: root.bundled.indexOf("icons") >= 0 ? "fonts/icons.ttf" : "" }
    readonly property bool glyphFont: bundled.indexOf("icons") >= 0
        || Qt.fontFamilies().some(f => f.toLowerCase().startsWith("symbols nerd font"))

    // ── Background: the lock screen's picture, else plain charcoal ───────
    readonly property string background: String(config.stringValue("background"))
    Image {
        anchors.fill: parent
        source: root.background === "" ? ""
              : root.background.startsWith("/") ? "file://" + root.background
              : Qt.resolvedUrl(root.background)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: status === Image.Ready
    }

    // ── Users and sessions, read through hidden delegates ────────────────
    Repeater {
        id: users
        model: userModel
        delegate: Item {
            required property string name
        }
    }
    Repeater {
        id: sessions
        model: sessionModel
        delegate: Item {
            required property string name
        }
    }

    property int userIndex: Math.max(0, userModel.lastIndex)
    property int sessionIndex: Math.max(0, sessionModel.lastIndex)
    // No users listed (hidden, or too many): type the name.
    readonly property bool typedUser: users.count === 0
    readonly property string userName: {
        if (typedUser) {
            return userField.input.text;
        }
        // count: re-read once the delegates exist (itemAt() alone isn't
        // tracked).
        const u = users.count > 0 ? users.itemAt(userIndex) : null;
        return u ? u.name : userModel.lastUser;
    }
    readonly property string sessionName: {
        const s = sessions.count > 0 ? sessions.itemAt(sessionIndex) : null;
        return s ? s.name : "";
    }
    readonly property string layoutName: {
        if (!keyboard.enabled || keyboard.layouts.length < 2) {
            return "";
        }
        const l = keyboard.layouts[keyboard.currentLayout];
        return l ? l.shortName : "";
    }

    function nextUser(step) {
        if (users.count > 1) {
            userIndex = (userIndex + step + users.count) % users.count;
            failed = false;
            passwordField.input.text = "";
        }
    }
    function nextSession(step) {
        if (sessions.count > 1) {
            sessionIndex = (sessionIndex + step + sessions.count) % sessions.count;
        }
    }
    function nextLayout() {
        if (keyboard.layouts.length > 1) {
            keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length;
        }
    }

    // ── Login ────────────────────────────────────────────────────────────
    property bool busy: false
    property bool failed: false
    property string message: ""

    function login() {
        if (busy || userName === "") {
            return;
        }
        busy = true;
        failed = false;
        message = "";
        sddm.login(userName, passwordField.input.text, sessionIndex);
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false;
            root.failed = true;
            passwordField.input.text = "";
            passwordField.input.forceActiveFocus();
        }
        function onLoginSucceeded() {
            root.busy = false;
        }
        function onInformationMessage(message) {
            root.message = message;
        }
    }

    Component.onCompleted: (typedUser ? userField : passwordField).input.forceActiveFocus()

    // ── Clock ────────────────────────────────────────────────────────────
    property date now: new Date()
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.now = new Date()
    }

    // hyprlock places things from the screen centre, upwards, for 1080p.
    readonly property real s: Math.max(0.6, Math.min(1.6, height / 1080))
    function at(offset) {
        return height / 2 - offset * s;
    }
    // hyprlock font sizes are Pango points at 96 dpi.
    function pt(size) {
        return Math.round(size * 96 / 72 * s);
    }

    // Dot wakes up while you type.
    Dot {
        x: (root.width - width) / 2
        y: root.at(320) - height / 2
        showZ: true
        dot: 6 * root.s
        gap: 3 * root.s
        mood: passwordField.input.text !== "" || root.busy || root.failed ? "awake" : "sleep"
    }

    Text {
        x: (root.width - width) / 2
        y: root.at(170) - height / 2
        text: Qt.formatTime(root.now, "HH:mm")
        color: root.tk.text
        font.family: root.tk.display
        font.pixelSize: root.pt(140)
        font.weight: Font.Bold
        // A bundled Doto is the variable font: Qt only lists its default
        // (Black) instance, so pick the weight on the axis.
        font.variableAxes: { "wght": 700 }
    }

    Text {
        x: (root.width - width) / 2
        y: root.at(70) - height / 2
        text: Qt.formatDate(root.now, "dddd  /  dd MMMM yyyy").toUpperCase()
        color: root.tk.textSecondary
        font.family: root.tk.mono
        font.pixelSize: root.pt(13)
    }

    // Dot-matrix row: host · session · layout. Session and layout change on
    // click. (Inline components can't see this file's ids: s comes in as a
    // property.)
    component InfoText: Text {
        property real s: 1
        readonly property Tokens tk: Tokens {}
        color: tk.textMuted
        font.family: tk.display
        font.pixelSize: Math.round(14 * 96 / 72 * s)
        font.weight: Font.Bold
        font.variableAxes: { "wght": 700 }
    }

    Row {
        x: (root.width - width) / 2
        y: root.at(36) - height / 2

        InfoText {
            s: root.s
            text: String(sddm.hostName).toUpperCase()
        }
        InfoText {
            s: root.s
            visible: sddm.hostName !== "" && root.sessionName !== ""
            text: "  ·  "
        }
        InfoText {
            s: root.s
            text: root.sessionName.toUpperCase()
            color: sessionArea.containsMouse ? root.tk.text : root.tk.textMuted
            MouseArea {
                id: sessionArea
                anchors.fill: parent
                anchors.margins: -4
                enabled: sessions.count > 1
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.nextSession(1)
            }
        }
        InfoText {
            s: root.s
            visible: root.layoutName !== ""
            text: "  ·  "
        }
        InfoText {
            s: root.s
            visible: root.layoutName !== ""
            text: root.layoutName.toUpperCase()
            color: layoutArea.containsMouse ? root.tk.text : root.tk.textMuted
            MouseArea {
                id: layoutArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.nextLayout()
            }
        }
    }

    // The user, in red (the accent, used once). Several users: click it or
    // press Tab for the next one.
    Text {
        visible: !root.typedUser
        x: (root.width - width) / 2
        y: root.at(-20) - height / 2
        text: users.count > 1 ? "‹  " + root.userName + "  ›" : root.userName
        color: root.tk.accent
        font.family: root.tk.mono
        font.pixelSize: root.pt(13)
        font.weight: Font.Bold
        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            enabled: users.count > 1
            cursorShape: Qt.PointingHandCursor
            onClicked: root.nextUser(1)
        }
    }

    // ── Fields ───────────────────────────────────────────────────────────
    component Field: Rectangle {
        id: field

        property real s: 1
        property alias input: input
        property string placeholder: ""
        property color placeholderColor: tk.textMuted
        property color outline: tk.border
        property bool secret: false

        signal keyPressed(var event)
        signal accepted()
        signal edited()

        readonly property Tokens tk: Tokens {}

        width: 360 * s
        height: 48 * s
        radius: 4
        color: tk.surface
        border.width: 1
        border.color: outline
        Behavior on border.color { ColorAnimation { duration: field.tk.animSmall } }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 16 * field.s
            anchors.rightMargin: 16 * field.s
            verticalAlignment: TextInput.AlignVCenter
            horizontalAlignment: TextInput.AlignHCenter
            clip: true
            color: field.secret ? "transparent" : field.tk.text
            selectedTextColor: field.secret ? "transparent" : field.tk.background
            selectionColor: field.secret ? "transparent" : field.tk.text
            echoMode: field.secret ? TextInput.Password : TextInput.Normal
            passwordMaskDelay: 0
            font.family: field.tk.mono
            font.pixelSize: Math.round(15 * field.s)
            cursorDelegate: Item {}
            Keys.onPressed: event => field.keyPressed(event)
            onAccepted: field.accepted()
            onTextChanged: field.edited()
        }

        // Typed characters as round dots, centred: hyprlock's dots_size 0.30
        // and dots_spacing 0.55 of the 48 px field.
        Row {
            anchors.centerIn: parent
            visible: field.secret
            spacing: Math.floor(7 * field.s)
            Repeater {
                model: Math.min(input.text.length, 16)
                Rectangle {
                    width: Math.round(7 * field.s) * 2
                    height: width
                    radius: width / 2
                    color: field.tk.text
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: input.text === ""
            text: field.placeholder
            color: field.placeholderColor
            font.family: field.tk.mono
            font.pixelSize: Math.round(12 * 96 / 72 * field.s)
            font.letterSpacing: 1.6
        }
    }

    Column {
        id: fields
        x: (root.width - width) / 2
        y: root.at(root.typedUser ? -40 : -90) - 24 * root.s
        spacing: 16 * root.s

        Field {
            id: userField
            s: root.s
            visible: root.typedUser
            placeholder: "USER"
            outline: input.activeFocus ? root.tk.borderStrong : root.tk.border
            onAccepted: passwordField.input.forceActiveFocus()
            onKeyPressed: event => {
                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Down) {
                    passwordField.input.forceActiveFocus();
                    event.accepted = true;
                }
            }
        }

        Field {
            id: passwordField
            s: root.s
            secret: true
            placeholder: root.failed ? "INCORRECT" : root.busy ? "CHECKING" : "PASSWORD"
            placeholderColor: root.failed ? root.tk.accent : root.tk.textMuted
            // hyprlock: red on failure, amber with caps lock, grey while checking.
            outline: root.failed ? root.tk.accent
                   : keyboard.capsLock ? root.tk.warning
                   : root.busy ? root.tk.textSecondary
                   : root.tk.border
            onAccepted: root.login()
            onEdited: {
                if (input.text !== "") {
                    root.failed = false;
                }
            }
            onKeyPressed: event => {
                if (event.key === Qt.Key_Up) {
                    root.nextSession(-1);
                } else if (event.key === Qt.Key_Down) {
                    root.nextSession(1);
                } else if (event.key === Qt.Key_Tab && !root.typedUser) {
                    root.nextUser(1);
                } else if (event.key === Qt.Key_Backtab) {
                    // Typing the name: back to it. Else the previous user.
                    if (root.typedUser) {
                        userField.input.forceActiveFocus();
                    } else {
                        root.nextUser(-1);
                    }
                } else {
                    return;
                }
                event.accepted = true;
            }
        }
    }

    // Caps lock, messages from PAM.
    Text {
        x: (root.width - width) / 2
        y: fields.y + fields.height + 14 * root.s
        visible: text !== ""
        text: keyboard.capsLock ? "CAPS LOCK" : root.message.toUpperCase()
        color: keyboard.capsLock ? root.tk.warning : root.tk.textMuted
        font.family: root.tk.mono
        font.pixelSize: root.pt(9)
        font.letterSpacing: 1.4
    }

    // ── Power, bottom right: restart and shut down arm on the first click ─
    property string armed: ""
    Timer {
        id: disarm
        interval: 3000
        onTriggered: root.armed = ""
    }

    function power(id) {
        if (id !== "suspend" && armed !== id) {
            armed = id;
            disarm.restart();
            return;
        }
        armed = "";
        if (id === "suspend") {
            sddm.suspend();
        } else if (id === "reboot") {
            sddm.reboot();
        } else {
            sddm.powerOff();
        }
    }

    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 24 * root.s }
        spacing: 8 * root.s

        Repeater {
            model: [
                { id: "suspend", label: "SLEEP", glyph: String.fromCodePoint(0xF0904), show: sddm.canSuspend },
                { id: "reboot", label: "RESTART", glyph: String.fromCodePoint(0xF0709), show: sddm.canReboot },
                { id: "poweroff", label: "SHUT DOWN", glyph: String.fromCodePoint(0xF0425), show: sddm.canPowerOff },
            ].filter(b => b.show)

            Rectangle {
                id: button

                required property var modelData
                readonly property bool isArmed: root.armed === modelData.id
                readonly property bool labelled: !root.glyphFont || isArmed || area.containsMouse

                width: content.width + 24 * root.s
                height: 40 * root.s
                radius: 4
                color: isArmed ? root.tk.accent : area.containsMouse ? root.tk.subtle : root.tk.surface
                border.width: isArmed ? 0 : 1
                border.color: root.tk.border
                Behavior on color { ColorAnimation { duration: root.tk.animHover } }
                Behavior on width { NumberAnimation { duration: root.tk.animSmall; easing.type: Easing.OutCubic } }

                Accessible.role: Accessible.Button
                Accessible.name: modelData.label

                Row {
                    id: content
                    anchors.centerIn: parent
                    spacing: 8 * root.s
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.glyphFont
                        text: button.modelData.glyph
                        color: root.tk.text
                        font.family: root.tk.icons
                        font.pixelSize: Math.round(18 * root.s)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: button.labelled
                        text: button.isArmed ? "CONFIRM" : button.modelData.label
                        color: root.tk.text
                        font.family: root.tk.mono
                        font.pixelSize: Math.round(10 * root.s)
                        font.letterSpacing: 1.4
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.power(button.modelData.id)
                }
            }
        }
    }

    // ── Key hints and branding, bottom centre ────────────────────────────
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 64 * root.s }
        text: "↵  LOG IN" + (sessions.count > 1 ? "    ↑ ↓  SESSION" : "")
              + (users.count > 1 ? "    TAB  USER" : "")
        color: root.tk.textDisabled
        font.family: root.tk.mono
        font.pixelSize: root.pt(10)
        font.letterSpacing: 1.4
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 28 * root.s }
        text: "MONO SLATE"
        color: root.tk.border
        font.family: root.tk.mono
        font.pixelSize: root.pt(11)
    }
}
