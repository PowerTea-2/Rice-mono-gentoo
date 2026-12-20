pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// User configuration, persisted as JSON outside the shell directory so that
// editing settings never touches presentation code.
//
//   $XDG_CONFIG_HOME/mono-slate/settings.json
//
// Every key has a default here. Missing keys fall back to the default; the
// file is created on first run. Values are clamped by consumers (see Theme).
Singleton {
    id: root

    readonly property string path: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const base = xdg && xdg.length > 0 ? xdg : Quickshell.env("HOME") + "/.config";
        return base + "/mono-slate/settings.json";
    }

    readonly property bool ready: file.loaded
    property alias appearance: adapter.appearance
    property alias oled: adapter.oled
    property alias typography: adapter.typography
    property alias animation: adapter.animation
    property alias bar: adapter.bar
    property alias telemetry: adapter.telemetry
    property alias launcher: adapter.launcher
    property alias dashboard: adapter.dashboard
    property alias overview: adapter.overview
    property alias calendar: adapter.calendar
    property alias gameMode: adapter.gameMode
    property alias wallpaper: adapter.wallpaper
    property alias recording: adapter.recording
    property alias display: adapter.display
    property alias notifications: adapter.notifications
    property alias osd: adapter.osd
    property alias battery: adapter.battery
    property alias brightness: adapter.brightness
    property alias visualiser: adapter.visualiser
    property alias weather: adapter.weather
    property alias desktopClock: adapter.desktopClock
    property alias behavior: adapter.behavior

    // Write immediately (bypasses the debounce).
    function save() { file.writeAdapter(); }

    Timer {
        id: saveTimer
        interval: 400
        onTriggered: file.writeAdapter()
    }

    FileView {
        id: file

        path: root.path
        watchChanges: true
        printErrors: false

        onFileChanged: reload()
        // After creating the file with defaults, load it so `ready` reflects disk.
        onSaved: if (!loaded) reload()
        // Debounced: a dragged settings slider changes values many times a second.
        onAdapterUpdated: saveTimer.restart()
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                console.info("[mono-slate] creating default config at", root.path);
                writeAdapter();
            } else {
                console.warn("[mono-slate] config load failed:", FileViewError.toString(error),
                             "- using defaults");
            }
        }

        JsonAdapter {
            id: adapter

            property JsonObject appearance: JsonObject {
                // "oled": true black, for the laptop's OLED panel.
                // "slate": the desktop's layered charcoal (LCD screens).
                property string palette: "oled"
                property string accent: "#D71921"
                // Surface opacity (0.5 - 1.0). Opaque on OLED: black is free,
                // translucency only shows what's behind.
                property real panelOpacity: 1.0
                // Request compositor blur behind shell surfaces (costs power).
                property bool blur: false
                property int radius: 6
                property bool borders: true
            }

            property JsonObject oled: JsonObject {
                // Move the bar's contents and the resting island along a small
                // orbit (±2 px sideways, ±1 px up and down), one step every
                // `pixelShiftMinutes`.
                property bool pixelShift: true
                property int pixelShiftMinutes: 3
                // Dim them after this many seconds without input (0: never)…
                property int idleDimSeconds: 45
                // …to this opacity.
                property real idleDimOpacity: 0.35
            }

            property JsonObject typography: JsonObject {
                property string display: "Doto"
                property string mono: "Noto Sans Mono"
                property string sans: "Noto Sans"
                property string icons: "Symbols Nerd Font Mono"
                // Global scale applied to every font size token (0.8 - 1.4).
                property real scale: 1.0
            }

            property JsonObject animation: JsonObject {
                property bool enabled: true
                // Multiplier on every duration token (0.5 = twice as fast).
                property real speed: 1.0
                property bool reducedMotion: false
            }

            property JsonObject bar: JsonObject {
                // "island": one surface per screen; the centre clock is a
                // dynamic island and notifications hang from the bar's right
                // end. "classic": the 1.x bar with separate panel windows.
                property string style: "island"
                // Island: hovering it while a player is up shows the controls.
                property bool islandPeek: true
                property int height: 32
                property bool showWindowTitle: true
                property bool showCpu: true
                property bool showRam: true
                property bool showGpu: true
                property bool showTray: true
                // Workspace slots always drawn, even if empty.
                property int workspaceCount: 10
                // Scratchpad chip, always shown: toggles special:<name>, or runs
                // the command when that workspace doesn't exist yet. Empty hides it.
                property string scratchpad: "mono-slate-terminal"
                property list<string> scratchpadCommand: ["ghostty", "--class=com.monoslate.scratchpad"]
                property list<string> audioClickCommand: ["pavucontrol"]
                property list<string> notificationsCommand: ["swaync-client", "-t"]
            }

            property JsonObject launcher: JsonObject {
                property int maxResults: 40
                // Recently used apps listed first when the query is empty.
                property int recentCount: 6
                // Prefix for apps with Terminal=true and for nothing else.
                property list<string> terminal: ["ghostty", "-e"]
                property int width: 560
                property int visibleRows: 8
                // Dim the screen behind the launcher (0 disables).
                property real scrim: 0.35
                // Last row of a search, or "?query": open this URL with %s
                // replaced by the query. Empty turns it off.
                property string webSearch: "https://duckduckgo.com/?q=%s"
            }

            property JsonObject dashboard: JsonObject {
                property int width: 460
                property int weekStart: 1          // 0 Sunday, 1 Monday
            }

            property JsonObject overview: JsonObject {
                // Thumbnails show the windows as they change (screen capture
                // while the overview is open). Off: one still frame each.
                property bool live: true
                // Workspaces along the top: click one to switch, drop a
                // window on one to move it there.
                property bool workspaces: true
            }

            property JsonObject recording: JsonObject {
                // Where mono-slate-record saves (it reads this setting).
                property string folder: "~/Videos/Recordings"
                property int listCount: 5
            }

            property JsonObject wallpaper: JsonObject {
                // The picture the shell draws behind everything; empty: black.
                property string path: ""
                // Your pictures for the picker; empty: ~/Pictures/Wallpapers.
                property string folder: ""
                // Darkens the picture (0 to 0.8): less light from the panel.
                property real dim: 0
            }

            property JsonObject gameMode: JsonObject {
                property bool enabled: false
                property bool noGaps: true                // also drop gaps
                property bool silenceNotifications: true  // only critical popups
            }

            property JsonObject calendar: JsonObject {
                property bool holidays: true       // Croatian public holidays
                property bool observances: true    // Christmas Eve, Mother's Day, …
                property bool events: true         // your .ics calendars
                // vdirsyncer/khal storage: one subfolder per calendar.
                property string path: "~/.local/share/calendars"
            }

            property JsonObject desktopClock: JsonObject {
                property bool enabled: false
                // top-left | bottom-left | center | top-right | bottom-right
                property string position: "bottom-left"
                property int margin: 56
                property real scale: 1.0
            }

            property JsonObject display: JsonObject {
                // Night light via hyprsunset; state persists across restarts.
                property bool nightLight: false
                property int nightLightTemperature: 4500
                // On at `from`, off at `to` (24 h "HH:MM"; may cross midnight).
                property bool nightLightSchedule: false
                property string nightLightFrom: "20:00"
                property string nightLightTo: "07:00"
                // Bookkeeping: the last switch time the schedule acted on (ms).
                property real nightLightScheduleApplied: 0
            }

            property JsonObject notifications: JsonObject {
                // Own org.freedesktop.Notifications (no SwayNC on the laptop).
                property bool server: true
                property bool dnd: false
                // Popup timeout (ms) when the sender doesn't specify one, or
                // for every popup with appTimeouts off.
                property int timeout: 5000
                // Honour the timeout an app asks for (2-60 s; "never" only
                // with buttons to press). Critical ones stay either way.
                property bool appTimeouts: true
                // Players' "now playing" notifications pop up (the OSD shows
                // track changes too); history keeps the latest either way.
                property bool trackPopups: true
                property int historyLimit: 50
                property int maxPopups: 4
                property int width: 380
            }

            property JsonObject osd: JsonObject {
                property bool enabled: true
                property int timeout: 1500
                property int bottomMargin: 120
            }

            property JsonObject battery: JsonObject {
                // Percent left (on battery) at which the island warns; the
                // critical one also sends a notification that stays.
                property int low: 15
                property int critical: 5
            }

            property JsonObject brightness: JsonObject {
                // Perceptual step per key press or scroll notch (0.01 - 0.25).
                property real step: 0.05
                // raw = max · level^exponent (1 = linear, 2 ≈ even steps to the eye).
                property real exponent: 2.0
                // Lowest level keys and sliders go to; never fully off.
                property real minimum: 0.02
            }

            property JsonObject visualiser: JsonObject {
                // cava spectrum + the "Dot" mascot. cava only runs while
                // something plays and a visible surface shows it.
                property bool enabled: true
                property bool mascot: true
                property bool inBar: false
                property int bars: 24
                property int framerate: 30
            }

            property JsonObject weather: JsonObject {
                // Open-Meteo; off by default (third-party network calls).
                property bool enabled: false
                property string place: ""
                property real latitude: 0
                property real longitude: 0
                property string units: "metric"      // "metric" | "imperial"
                property int refreshMinutes: 30
            }

            property JsonObject telemetry: JsonObject {
                property int cpuInterval: 1000
                property int memoryInterval: 2000
                property int gpuInterval: 1000
                // Interval while no visible consumer needs fast updates.
                property int idleInterval: 5000
                // Dashboard-only sources (temperatures, network rate, uptime).
                property int sensorInterval: 2000
                property int storageInterval: 10000
                // Samples kept for graphs.
                property int history: 60
            }

            property JsonObject behavior: JsonObject {
                // Caffeine supervisor (bin/mono-slate-caffeine, linked by install.sh).
                property string caffeineScript: Quickshell.env("HOME") + "/.local/bin/mono-slate-caffeine"
            }
        }
    }
}
