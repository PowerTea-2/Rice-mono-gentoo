pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Shared, shell-wide UI state. Only one overlay is open at a time.
Singleton {
    id: root

    // Fedora laptop edition (OLED), forked from MONO SLATE 1.3.1.
    readonly property string edition: "OLED"
    readonly property string version: "1.0.3"
    readonly property string basedOn: "1.3.1"

    // Island layout (default) or the classic bar + panel windows.
    readonly property bool islandMode: Config.bar.style !== "classic"

    // Name of the open overlay ("" when none): "launcher", "dashboard",
    // "notifications", "session", "settings", "overview".
    property string overlay: ""

    // Island mode: the screen the open overlay lives on, picked when it
    // opens. "" = unknown (no Hyprland): any screen may host it. "-" while
    // closed, so nothing shows on a stale screen before the pick.
    property string overlayScreen: "-"
    onOverlayChanged: {
        if (overlay === "") {
            overlayScreen = "-";
            return;
        }
        const s = focusedScreen();
        overlayScreen = s ? s.name : "";
    }

    // Dashboard sections, in tab order. The section persists between openings.
    readonly property list<string> dashboardSections: ["overview", "audio", "network", "media", "power", "display", "system"]
    property string dashboardSection: "overview"

    property string settingsCategory: "appearance"

    // Session action to focus when the session menu next opens ("" = first).
    property string sessionFocus: ""

    function openSession(focus: string) {
        sessionFocus = focus;
        overlay = "session";
    }

    // Launcher content: "apps" (default) or "clipboard" (Super+V).
    property string launcherMode: "apps"

    function openLauncher(mode: string) {
        if (overlay === "launcher" && launcherMode === mode) { closeOverlay(); return; }
        launcherMode = mode;
        overlay = "launcher";
    }

    readonly property bool dashboardOpen: overlay === "dashboard"
    readonly property bool notificationsOpen: overlay === "notifications"

    // The screen Hyprland has focus on (fallback: the first screen). Overlays
    // pick this once when they open, so they never jump between monitors.
    function focusedScreen() {
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++)
            if (screens[i].name === name) return screens[i];
        return screens.length > 0 ? screens[0] : null;
    }

    function toggleOverlay(name: string) {
        overlay = overlay === name ? "" : name;
    }

    function closeOverlay() { overlay = ""; }

    // Opens the dashboard on `section`; toggles it closed if it's already
    // showing that section (so a bar module acts like a switch).
    function showDashboard(section: string) {
        if (dashboardSections.indexOf(section) < 0) section = "overview";
        if (dashboardOpen && dashboardSection === section) {
            closeOverlay();
            return;
        }
        dashboardSection = section;
        overlay = "dashboard";
    }

    function cycleDashboardSection(delta: int) {
        const n = dashboardSections.length;
        const i = dashboardSections.indexOf(dashboardSection);
        dashboardSection = dashboardSections[((i + delta) % n + n) % n];
    }
}
