import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Settings: category list on the left, rows on the right. Every control
// writes straight to Config (persisted, debounced, applied live). Only
// options that are actually implemented appear here.
Rectangle {
    id: root

    property real progress: 1
    // Lives in ShellState so inline components (Page) can read it.
    readonly property string category: ShellState.settingsCategory

    signal closeRequested()

    readonly property var categories: [
        { id: "appearance", label: "Appearance" },
        { id: "oled", label: "OLED care" },
        { id: "typography", label: "Typography" },
        { id: "animation", label: "Animation" },
        { id: "bar", label: "Bar" },
        { id: "launcher", label: "Launcher" },
        { id: "dashboard", label: "Dashboard" },
        { id: "overview", label: "Overview" },
        { id: "notifications", label: "Notifications" },
        { id: "osd", label: "OSD & Display" },
        { id: "desktop", label: "Desktop" },
        { id: "media", label: "Media" },
        { id: "weather", label: "Weather" },
        { id: "telemetry", label: "Telemetry" },
        { id: "about", label: "About" },
    ]

    function focusPanel() {
        Qt.callLater(() => {
            keys.forceActiveFocus();
            playRows();
        });
    }

    // Cascade the rows of the visible page.
    function playRows() {
        for (let i = 0; i < pages.children.length; i++) {
            if (pages.children[i].visible) {
                rows.target = pages.children[i];
                rows.play();
                return;
            }
        }
    }

    Stagger { id: rows; rise: 8 }

    function move(delta) {
        const i = categories.findIndex(c => c.id === category);
        ShellState.settingsCategory = categories[(i + delta + categories.length) % categories.length].id;
    }

    width: 820
    height: 600
    radius: Theme.radius
    color: Theme.alpha(Theme.color.surface, Math.min(1, Theme.panelOpacity + 0.08))
    border.width: Theme.hairline
    border.color: Theme.color.border
    clip: true
    opacity: Math.min(1, progress * 1.4)
    scale: 0.96 + 0.04 * progress

    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) root.closeRequested();
            else if (event.key === Qt.Key_Down || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier))) root.move(1);
            else if (event.key === Qt.Key_Up || (event.key === Qt.Key_Backtab && (event.modifiers & Qt.ControlModifier))) root.move(-1);
            else return;
            event.accepted = true;
        }
    }

    // ── Sidebar ────────────────────────────────────────────────────────────
    Rectangle {
        id: sidebar
        width: 200
        height: parent.height
        color: Theme.alpha(Theme.color.background, 0.5)

        Column {
            x: Theme.space.l
            y: Theme.space.xl
            width: parent.width - Theme.space.l * 2
            spacing: 2

            Txt {
                text: "SETTINGS"
                font.pixelSize: Theme.size.small
                font.letterSpacing: 1.8
                bottomPadding: Theme.space.l
                leftPadding: Theme.space.m
            }

            Repeater {
                model: root.categories

                Rectangle {
                    id: cat
                    required property var modelData
                    readonly property bool current: root.category === modelData.id
                    width: parent.width
                    height: 32
                    radius: Theme.radiusSmall
                    color: current ? Theme.color.elevated : catArea.containsMouse ? Theme.alpha(Theme.color.elevated, 0.5) : "transparent"

                    Rectangle {
                        visible: cat.current
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: 2; height: 14
                        color: Theme.color.accent
                    }

                    Txt {
                        anchors { left: parent.left; leftMargin: Theme.space.m + 2; verticalCenter: parent.verticalCenter }
                        role: "sans"
                        text: cat.modelData.label
                        color: cat.current ? Theme.color.text : Theme.color.textSecondary
                        font.pixelSize: Theme.size.body
                    }

                    MouseArea {
                        id: catArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.settingsCategory = cat.modelData.id
                    }
                }
            }
        }

        Txt {
            anchors { left: parent.left; bottom: parent.bottom; margins: Theme.space.l }
            text: "↑↓ SECTIONS  ·  ESC CLOSE"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.0
        }
    }

    // ── Pages ──────────────────────────────────────────────────────────────
    Flickable {
        id: page

        anchors { left: sidebar.right; right: parent.right; top: parent.top; bottom: parent.bottom
                  leftMargin: Theme.space.xxl; rightMargin: Theme.space.xxl; topMargin: Theme.space.xl; bottomMargin: Theme.space.l }
        contentWidth: width
        contentHeight: pages.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Connections {
            target: root
            function onCategoryChanged() {
                page.contentY = 0;
                Qt.callLater(root.playRows);
            }
        }

        Item {
            id: pages
            width: page.width
            height: {
                for (let i = 0; i < children.length; i++)
                    if (children[i].visible) return children[i].implicitHeight;
                return 0;
            }

            // ── Appearance ─────────────────────────────────────────────────
            Page {
                name: "appearance"
                title: "Appearance"

                SettingRow {
                    kind: "choice"; label: "Palette"
                    description: Theme.oled ? "True black: unlit pixels on an OLED panel. Hairlines separate the surfaces."
                                            : "Layered charcoal, for LCD screens."
                    options: [{ label: "OLED", value: "oled" }, { label: "Slate", value: "slate" }]
                    current: Theme.oled ? "oled" : "slate"
                    onChose: v => Config.appearance.palette = v
                }
                SettingRow {
                    kind: "custom"
                    label: "Accent"
                    description: "Used sparingly: active indicators, alerts, critical notifications."

                    Row {
                        spacing: Theme.space.m

                        Repeater {
                            model: ["#D71921", "#E2B866", "#A6C48A", "#7AA2D6", "#B48EAD", "#EEEEEE"]

                            Rectangle {
                                id: sw
                                required property string modelData
                                readonly property bool current: Config.appearance.accent.toUpperCase() === modelData
                                width: 28; height: 28
                                radius: Theme.radiusSmall
                                color: modelData
                                border.width: current ? 2 : 0
                                border.color: Theme.color.text
                                Rectangle {
                                    visible: sw.current
                                    anchors.centerIn: parent
                                    width: 6; height: 6; radius: 1
                                    color: Theme.color.background
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Config.appearance.accent = sw.modelData }
                            }
                        }
                    }
                }
                SettingRow {
                    kind: "text"
                    label: "Custom accent"
                    description: "Any #RRGGBB colour."
                    text: Config.appearance.accent
                    placeholder: "#D71921"
                    valid: /^#[0-9a-fA-F]{6}$/.test(text)
                    onCommitted: t => { if (/^#[0-9a-fA-F]{6}$/.test(t.trim())) Config.appearance.accent = t.trim().toUpperCase(); }
                }
                SettingRow {
                    kind: "range"; label: "Panel opacity"
                    description: "Surface opacity of the bar and panels. Lower is more translucent."
                    value: Config.appearance.panelOpacity; from: 0.5; to: 1; step: 0.01; decimals: 2
                    onChanged: v => Config.appearance.panelOpacity = v
                }
                SettingRow {
                    kind: "switch"; label: "Background blur"
                    description: "Requests compositor blur behind shell surfaces where supported."
                    checked: Config.appearance.blur
                    onToggled: Config.appearance.blur = !Config.appearance.blur
                }
                SettingRow {
                    kind: "range"; label: "Corner radius"
                    value: Config.appearance.radius; from: 0; to: 12; step: 1; unit: " px"
                    onChanged: v => Config.appearance.radius = Math.round(v)
                }
                SettingRow {
                    kind: "switch"; label: "Hairline borders"
                    checked: Config.appearance.borders
                    onToggled: Config.appearance.borders = !Config.appearance.borders
                }
            }

            // ── OLED care ──────────────────────────────────────────────────
            Page {
                name: "oled"
                title: "OLED care"

                SettingRow {
                    kind: "switch"; label: "Pixel shift"
                    description: "The bar's contents and the resting island move one pixel along a small loop (2 px sideways, 1 px up or down at most), so no edge stays on the same pixels."
                    checked: Config.oled.pixelShift
                    onToggled: Config.oled.pixelShift = !Config.oled.pixelShift
                }
                SettingRow {
                    kind: "range"; label: "Shift every"
                    value: Config.oled.pixelShiftMinutes; from: 1; to: 15; step: 1; unit: " min"
                    onChanged: v => Config.oled.pixelShiftMinutes = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Dim when idle after"
                    description: "Without input for this long, the bar's contents dim. Any input brings them back. 0 turns it off."
                    value: Config.oled.idleDimSeconds; from: 0; to: 300; step: 5; unit: " s"
                    onChanged: v => Config.oled.idleDimSeconds = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Dimmed to"
                    value: Config.oled.idleDimOpacity; from: 0.1; to: 0.8; step: 0.05; decimals: 2
                    onChanged: v => Config.oled.idleDimOpacity = v
                }
            }

            // ── Typography ─────────────────────────────────────────────────
            Page {
                name: "typography"
                title: "Typography"

                FontRow { label: "Display font"; note: "Clocks and large figures."; key: "display" }
                FontRow { label: "Monospace font"; note: "Labels and telemetry."; key: "mono" }
                FontRow { label: "Interface font"; note: "Names, titles and body text."; key: "sans" }
                FontRow { label: "Icon font"; note: "Nerd Font glyphs."; key: "icons" }
                SettingRow {
                    kind: "range"; label: "Text scale"
                    value: Config.typography.scale; from: 0.8; to: 1.4; step: 0.05; decimals: 2; unit: "×"
                    onChanged: v => Config.typography.scale = v
                }
            }

            // ── Animation ──────────────────────────────────────────────────
            Page {
                name: "animation"
                title: "Animation"

                SettingRow {
                    kind: "switch"; label: "Animations"
                    checked: Config.animation.enabled
                    onToggled: Config.animation.enabled = !Config.animation.enabled
                }
                SettingRow {
                    kind: "switch"; label: "Reduced motion"
                    description: "Removes movement and fades; state changes are instant."
                    checked: Config.animation.reducedMotion
                    onToggled: Config.animation.reducedMotion = !Config.animation.reducedMotion
                }
                SettingRow {
                    kind: "range"; label: "Duration"
                    description: "Multiplier on every animation. Below 1 is faster."
                    value: Config.animation.speed; from: 0.5; to: 2; step: 0.05; decimals: 2; unit: "×"
                    onChanged: v => Config.animation.speed = v
                }
            }

            // ── Bar ────────────────────────────────────────────────────────
            Page {
                name: "bar"
                title: "Bar"

                SettingRow {
                    kind: "choice"; label: "Style"
                    description: Config.bar.style === "classic"
                        ? "Classic: the bar plus separate panel windows (MONO SLATE 1.2)."
                        : "Island: the clock morphs into levels, media and panels; notifications hang from the bar's right end."
                    options: [{ label: "Island", value: "island" }, { label: "Classic", value: "classic" }]
                    current: Config.bar.style === "classic" ? "classic" : "island"
                    onChose: v => Config.bar.style = v
                }
                SettingRow {
                    kind: "switch"; label: "Peek on hover"
                    description: "Island: pointing at it while a player is up shows the controls."
                    checked: Config.bar.islandPeek
                    onToggled: Config.bar.islandPeek = !checked
                }
                SettingRow {
                    kind: "range"; label: "Height"
                    value: Config.bar.height; from: 24; to: 48; step: 1; unit: " px"
                    onChanged: v => Config.bar.height = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Workspace slots"
                    value: Config.bar.workspaceCount; from: 1; to: 20; step: 1
                    onChanged: v => Config.bar.workspaceCount = Math.round(v)
                }
                SettingRow {
                    kind: "text"; label: "Scratchpad workspace"
                    description: "Special workspace for the bar's terminal chip. Empty hides the chip."
                    text: Config.bar.scratchpad
                    placeholder: "mono-slate-terminal"
                    onCommitted: t => Config.bar.scratchpad = t.trim().replace(/^special:/, "")
                }
                SettingRow {
                    kind: "text"; label: "Scratchpad command"
                    description: "Runs when the scratchpad isn't open yet. Space-separated."
                    text: Config.bar.scratchpadCommand.join(" ")
                    placeholder: "ghostty --class=com.monoslate.scratchpad"
                    onCommitted: t => { const parts = t.trim().split(/\s+/).filter(x => x); if (parts.length) Config.bar.scratchpadCommand = parts; }
                }
                SettingRow { kind: "switch"; label: "Window title"; checked: Config.bar.showWindowTitle; onToggled: Config.bar.showWindowTitle = !checked }
                SettingRow { kind: "switch"; label: "CPU readout"; checked: Config.bar.showCpu; onToggled: Config.bar.showCpu = !checked }
                SettingRow { kind: "switch"; label: "RAM readout"; checked: Config.bar.showRam; onToggled: Config.bar.showRam = !checked }
                SettingRow { kind: "switch"; label: "GPU readout"; checked: Config.bar.showGpu; onToggled: Config.bar.showGpu = !checked }
                SettingRow { kind: "switch"; label: "System tray"; checked: Config.bar.showTray; onToggled: Config.bar.showTray = !checked }
            }

            // ── Launcher ───────────────────────────────────────────────────
            Page {
                name: "launcher"
                title: "Launcher"

                SettingRow {
                    kind: "range"; label: "Recent apps"
                    description: "Shown first when the search is empty."
                    value: Config.launcher.recentCount; from: 0; to: 12; step: 1
                    onChanged: v => Config.launcher.recentCount = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Visible rows"
                    value: Config.launcher.visibleRows; from: 4; to: 14; step: 1
                    onChanged: v => Config.launcher.visibleRows = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Width"
                    value: Config.launcher.width; from: 420; to: 900; step: 10; unit: " px"
                    onChanged: v => Config.launcher.width = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Background dim"
                    value: Config.launcher.scrim; from: 0; to: 0.8; step: 0.05; decimals: 2
                    onChanged: v => Config.launcher.scrim = v
                }
                SettingRow {
                    kind: "text"; label: "Terminal command"
                    description: "Prefix for apps with Terminal=true. Space-separated."
                    text: Config.launcher.terminal.join(" ")
                    placeholder: "ghostty -e"
                    onCommitted: t => { const parts = t.trim().split(/\s+/).filter(x => x); if (parts.length) Config.launcher.terminal = parts; }
                }
                SettingRow {
                    kind: "text"; label: "Web search"
                    description: "Last row of every search, or type ?query. %s stands for the query; empty turns it off."
                    text: Config.launcher.webSearch
                    placeholder: "Off"
                    valid: Config.launcher.webSearch.trim() === "" || Apps.webSearchOn
                    onCommitted: t => Config.launcher.webSearch = t.trim()
                }
            }

            // ── Dashboard ──────────────────────────────────────────────────
            Page {
                name: "dashboard"
                title: "Dashboard"

                SettingRow {
                    kind: "range"; label: "Width"
                    value: Config.dashboard.width; from: 400; to: 640; step: 10; unit: " px"
                    onChanged: v => Config.dashboard.width = Math.round(v)
                }
                SettingRow {
                    kind: "choice"; label: "Week starts on"
                    options: [{ label: "Monday", value: 1 }, { label: "Sunday", value: 0 }]
                    current: Config.dashboard.weekStart
                    onChose: v => Config.dashboard.weekStart = v
                }
                SettingRow {
                    kind: "switch"; label: "Public holidays"
                    description: "Croatian public holidays in the calendar (red dot)."
                    checked: Config.calendar.holidays
                    onToggled: Config.calendar.holidays = !Config.calendar.holidays
                }
                SettingRow {
                    kind: "switch"; label: "Observances"
                    description: "Christmas Eve, Mother's Day, St. Nicholas, Halloween and similar."
                    checked: Config.calendar.observances
                    onToggled: Config.calendar.observances = !Config.calendar.observances
                }
                SettingRow {
                    kind: "switch"; label: "Calendar events"
                    description: Events.folderFound ? Events.events.length + " events read from the folder below."
                                                     : "No folder yet. Set up vdirsyncer or khal (see README)."
                    checked: Config.calendar.events
                    onToggled: Config.calendar.events = !Config.calendar.events
                }
                SettingRow {
                    kind: "text"; label: "Calendar folder"
                    description: "vdirsyncer/khal storage path, one subfolder per calendar."
                    text: Config.calendar.path
                    placeholder: "~/.local/share/calendars"
                    onCommitted: t => { if (t.trim()) { Config.calendar.path = t.trim(); Events.lastRead = 0; Events.refresh(); } }
                }
            }

            // ── Overview ───────────────────────────────────────────────────
            Page {
                name: "overview"
                title: "Overview"

                SettingRow {
                    kind: "switch"; label: "Live thumbnails"
                    description: "Windows keep updating while the overview is open. Off: one still frame each, which uses less power."
                    checked: Config.overview.live
                    onToggled: Config.overview.live = !Config.overview.live
                }
                SettingRow {
                    kind: "switch"; label: "Workspace strip"
                    description: "Workspaces along the top: click one to switch to it, drop a window on one to move it there."
                    checked: Config.overview.workspaces
                    onToggled: Config.overview.workspaces = !Config.overview.workspaces
                }
            }

            // ── Notifications ──────────────────────────────────────────────
            Page {
                name: "notifications"
                title: "Notifications"

                SettingRow {
                    kind: "custom"
                    label: "Notification daemon"
                    description: Notifications.serverActive ? "MONO SLATE handles notifications."
                               : Notifications.serverEnabled ? "Enabled, but SwayNC still holds the name."
                               : "SwayNC handles notifications."
                    Txt {
                        text: Notifications.serverActive
                              ? "To hand back: mono-slate-shell use-swaync"
                              : "To switch: mono-slate-shell use-notifications"
                        color: Theme.color.textSecondary
                        font.pixelSize: Theme.size.small
                    }
                }
                SettingRow { kind: "switch"; label: "Do Not Disturb"; description: "Only critical notifications pop up."
                             checked: Config.notifications.dnd; onToggled: Config.notifications.dnd = !checked }
                SettingRow { kind: "switch"; label: "Use apps' timeouts"
                             description: "Keep a popup up as long as its app asks (2–60 s). Off: every popup uses the timeout below."
                             checked: Config.notifications.appTimeouts; onToggled: Config.notifications.appTimeouts = !checked }
                SettingRow {
                    kind: "range"; label: "Popup timeout"
                    description: Config.notifications.appTimeouts ? "When the sending app doesn't set one." : "For every popup."
                    value: Config.notifications.timeout / 1000; from: 2; to: 15; step: 0.5; decimals: 1; unit: " s"
                    onChanged: v => Config.notifications.timeout = Math.round(v * 1000)
                }
                SettingRow { kind: "switch"; label: "Track popups"
                             description: "Players' now-playing notifications pop up. Each new track replaces the last; the OSD shows track changes too."
                             checked: Config.notifications.trackPopups; onToggled: Config.notifications.trackPopups = !checked }
                SettingRow {
                    kind: "range"; label: "Popups on screen"
                    value: Config.notifications.maxPopups; from: 1; to: 8; step: 1
                    onChanged: v => Config.notifications.maxPopups = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "History size"
                    value: Config.notifications.historyLimit; from: 10; to: 200; step: 10
                    onChanged: v => Config.notifications.historyLimit = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Width"
                    value: Config.notifications.width; from: 300; to: 520; step: 10; unit: " px"
                    onChanged: v => Config.notifications.width = Math.round(v)
                }
            }

            // ── OSD & Display ──────────────────────────────────────────────
            Page {
                name: "osd"
                title: "OSD & Display"

                SettingRow { kind: "switch"; label: "On-screen display"; description: "Volume, microphone and track changes."
                             checked: Config.osd.enabled; onToggled: Config.osd.enabled = !checked }
                SettingRow {
                    kind: "range"; label: "OSD duration"
                    value: Config.osd.timeout / 1000; from: 0.5; to: 4; step: 0.1; decimals: 1; unit: " s"
                    onChanged: v => Config.osd.timeout = Math.round(v * 1000)
                }
                SettingRow {
                    kind: "range"; label: "OSD distance from bottom"
                    description: "Classic layout; the island shows levels at the top."
                    value: Config.osd.bottomMargin; from: 20; to: 400; step: 10; unit: " px"
                    onChanged: v => Config.osd.bottomMargin = Math.round(v)
                }
                SettingRow { kind: "switch"; label: "Night light"; checked: Display.nightLight; onToggled: Display.setNightLight(!checked) }
                SettingRow {
                    kind: "range"; label: "Night light temperature"
                    value: Display.temperature; from: Display.minTemperature; to: Display.maxTemperature; step: 100; unit: " K"
                    onChanged: v => Display.setTemperature(v)
                }
                SettingRow { kind: "switch"; label: "Night light schedule"
                             description: Display.scheduleValid
                                 ? "On at " + Config.display.nightLightFrom + ", off at " + Config.display.nightLightTo + ". Switching it by hand holds until the next of those."
                                 : "Set two different times below (24 h, HH:MM)."
                             checked: Config.display.nightLightSchedule; onToggled: Display.setSchedule(!checked) }
                SettingRow {
                    kind: "text"; label: "Schedule: on at"
                    text: Config.display.nightLightFrom
                    placeholder: "20:00"
                    valid: Display.scheduleFrom >= 0
                    onCommitted: t => Display.setScheduleTimes(t, Config.display.nightLightTo)
                }
                SettingRow {
                    kind: "text"; label: "Schedule: off at"
                    text: Config.display.nightLightTo
                    placeholder: "07:00"
                    valid: Display.scheduleTo >= 0
                    onCommitted: t => Display.setScheduleTimes(Config.display.nightLightFrom, t)
                }
                SettingRow { kind: "switch"; label: "Game mode"
                             description: "Turns off Hyprland animations, blur and shadows until you switch it off. Your config is not edited."
                             checked: GameMode.active; onToggled: GameMode.toggle() }
                SettingRow { kind: "switch"; label: "Game mode: no gaps"; description: "Also remove gaps between windows."
                             checked: Config.gameMode.noGaps; onToggled: Config.gameMode.noGaps = !checked }
                SettingRow { kind: "switch"; label: "Game mode: silence popups"; description: "Only critical notifications pop up while it's on."
                             checked: Config.gameMode.silenceNotifications; onToggled: Config.gameMode.silenceNotifications = !checked }
            }

            // ── Desktop: wallpaper and clock ───────────────────────────────
            Page {
                name: "desktop"
                title: "Desktop"

                SettingRow {
                    kind: "custom"
                    label: "Wallpaper"
                    description: Config.wallpaper.path === "" ? "Black: the panel's pixels stay off."
                               : Config.wallpaper.path.replace(Wallpapers.home, "~")
                    Row {
                        spacing: Theme.space.m
                        Chip {
                            implicitHeight: 28
                            onClicked: { root.closeRequested(); ShellState.openLauncher("wallpapers"); }
                            Txt { text: "CHOOSE  ·  SUPER + B"; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2 }
                        }
                        Chip {
                            implicitHeight: 28
                            visible: Config.wallpaper.path !== ""
                            onClicked: Config.wallpaper.path = ""
                            Txt { text: "BLACK"; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2 }
                        }
                    }
                }
                SettingRow {
                    kind: "text"; label: "Your wallpaper folder"
                    description: "Pictures in it show in the picker, beside true black and the MONO SLATE ones."
                    text: Config.wallpaper.folder
                    placeholder: "~/Pictures/Wallpapers"
                    onCommitted: t => Config.wallpaper.folder = t.trim()
                }
                SettingRow {
                    kind: "range"; label: "Dim the wallpaper"
                    description: "Darker is less light from the panel and less wear."
                    value: Config.wallpaper.dim; from: 0; to: 0.8; step: 0.05; decimals: 2
                    onChanged: v => Config.wallpaper.dim = v
                }

                SettingRow { kind: "switch"; label: "Clock on the wallpaper"; description: "Large Doto clock and date below all windows. Clicks pass through."
                             checked: Config.desktopClock.enabled; onToggled: Config.desktopClock.enabled = !checked }
                SettingRow {
                    kind: "choice"; label: "Position"
                    options: [{ label: "Top left", value: "top-left" }, { label: "Bottom left", value: "bottom-left" },
                              { label: "Center", value: "center" }, { label: "Top right", value: "top-right" },
                              { label: "Bottom right", value: "bottom-right" }]
                    current: Config.desktopClock.position
                    onChose: v => Config.desktopClock.position = v
                }
                SettingRow {
                    kind: "range"; label: "Size"
                    value: Config.desktopClock.scale; from: 0.5; to: 2; step: 0.05; decimals: 2; unit: "\u00d7"
                    onChanged: v => Config.desktopClock.scale = v
                }
                SettingRow {
                    kind: "range"; label: "Distance from edges"
                    value: Config.desktopClock.margin; from: 0; to: 200; step: 4; unit: " px"
                    onChanged: v => Config.desktopClock.margin = Math.round(v)
                }
            }

            // ── Media ──────────────────────────────────────────────────────
            Page {
                name: "media"
                title: "Media"

                SettingRow { kind: "switch"; label: "Visualiser"; description: "cava spectrum in the dashboard. cava only runs while something plays and the spectrum is on screen."
                             checked: Config.visualiser.enabled; onToggled: Config.visualiser.enabled = !checked }
                SettingRow { kind: "switch"; label: "Dot"; description: "The dot-matrix mascot. Dances to the beat, sleeps when nothing plays."
                             checked: Config.visualiser.mascot; onToggled: Config.visualiser.mascot = !checked }
                SettingRow { kind: "switch"; label: "Spectrum in the bar"; description: "A small strip next to the telemetry while music plays. Keeps cava running whenever something plays."
                             checked: Config.visualiser.inBar; onToggled: Config.visualiser.inBar = !checked }
                SettingRow {
                    kind: "range"; label: "Bars"
                    value: Config.visualiser.bars; from: 12; to: 48; step: 2
                    onChanged: v => Config.visualiser.bars = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Frame rate"
                    value: Config.visualiser.framerate; from: 15; to: 60; step: 5; unit: " fps"
                    onChanged: v => Config.visualiser.framerate = Math.round(v)
                }
            }

            // ── Weather ────────────────────────────────────────────────────
            Page {
                name: "weather"
                title: "Weather"

                SettingRow {
                    kind: "switch"; label: "Weather card"
                    description: "Uses Open-Meteo (no account). The place name is looked up once; afterwards only rounded coordinates (~1 km) are sent, every " + Config.weather.refreshMinutes + " minutes. Off by default."
                    checked: Config.weather.enabled
                    onToggled: Config.weather.enabled = !checked
                }
                SettingRow {
                    kind: "text"; label: "Place"
                    description: Weather.loading ? "Looking up\u2026"
                               : Weather.error !== "" ? Weather.error
                               : Config.weather.place !== "" ? "Using " + Config.weather.place + " (" + Config.weather.latitude + ", " + Config.weather.longitude + ")"
                               : "City name, e.g. Amsterdam. Press Enter to look it up."
                    text: Config.weather.place
                    placeholder: "City"
                    valid: Weather.error === ""
                    onCommitted: t => Weather.setPlace(t)
                }
                SettingRow {
                    kind: "choice"; label: "Units"
                    options: [{ label: "\u00b0C \u00b7 km/h", value: "metric" }, { label: "\u00b0F \u00b7 mph", value: "imperial" }]
                    current: Config.weather.units
                    onChose: v => Config.weather.units = v
                }
                SettingRow {
                    kind: "range"; label: "Refresh every"
                    value: Config.weather.refreshMinutes; from: 10; to: 120; step: 5; unit: " min"
                    onChanged: v => Config.weather.refreshMinutes = Math.round(v)
                }
            }

            // ── Telemetry ──────────────────────────────────────────────────
            Page {
                name: "telemetry"
                title: "Telemetry"

                SettingRow {
                    kind: "range"; label: "CPU interval"
                    value: Config.telemetry.cpuInterval; from: 250; to: 5000; step: 250; unit: " ms"
                    onChanged: v => Config.telemetry.cpuInterval = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Memory interval"
                    value: Config.telemetry.memoryInterval; from: 500; to: 10000; step: 500; unit: " ms"
                    onChanged: v => Config.telemetry.memoryInterval = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "GPU interval"
                    value: Config.telemetry.gpuInterval; from: 250; to: 5000; step: 250; unit: " ms"
                    onChanged: v => Config.telemetry.gpuInterval = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Sensor interval"
                    description: "Temperatures, uptime and power while the dashboard is open."
                    value: Config.telemetry.sensorInterval; from: 1000; to: 10000; step: 500; unit: " ms"
                    onChanged: v => Config.telemetry.sensorInterval = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Idle interval"
                    description: "Used when no visible readout needs fast updates."
                    value: Config.telemetry.idleInterval; from: 1000; to: 30000; step: 1000; unit: " ms"
                    onChanged: v => Config.telemetry.idleInterval = Math.round(v)
                }
                SettingRow {
                    kind: "range"; label: "Graph history (samples)"
                    value: Config.telemetry.history; from: 20; to: 300; step: 10
                    onChanged: v => Config.telemetry.history = Math.round(v)
                }
            }

            // ── About ──────────────────────────────────────────────────────
            Page {
                name: "about"
                title: "About"

                SettingRow {
                    kind: "custom"
                    label: "MONO SLATE " + ShellState.edition
                    description: "Technology, without the noise. The Fedora laptop edition."
                    Column {
                        width: parent.width
                        spacing: 2
                        KeyValue { label: "VERSION"; value: ShellState.version }
                        KeyValue { label: "BASED ON"; value: "MONO SLATE " + ShellState.basedOn }
                        KeyValue { label: "SETTINGS FILE"; value: Config.path }
                        KeyValue { label: "SHELL DIRECTORY"; value: Quickshell.shellDir }
                        KeyValue { label: "APPS INDEXED"; value: String(Apps.count) }
                    }
                }
                SettingRow {
                    kind: "custom"
                    label: "Edit as JSON"
                    description: "Opens settings.json in your default editor. Changes apply on save."
                    Chip {
                        implicitHeight: 28
                        onClicked: { Quickshell.execDetached(["xdg-open", Config.path]); root.closeRequested(); }
                        Txt { text: "OPEN SETTINGS.JSON ↗"; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2 }
                    }
                }
            }
        }
    }

    component Page: Column {
        property string name
        property string title
        width: parent ? parent.width : 0
        visible: ShellState.settingsCategory === name
        spacing: 0

        Txt {
            text: parent.title
            role: "sans"
            font.pixelSize: Theme.size.title + 2
            font.weight: Font.Medium
            bottomPadding: Theme.space.xl
        }
    }

    component FontRow: SettingRow {
        property string key
        property string note
        kind: "text"
        text: Config.typography[key]
        valid: Theme.fontExists(text)
        description: (valid ? "" : "Not installed, so a fallback is used. ") + note
        onCommitted: t => { if (t.trim() !== "") Config.typography[key] = t.trim(); }
    }
}
