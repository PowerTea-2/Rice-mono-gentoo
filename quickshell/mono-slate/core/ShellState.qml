pragma Singleton

import QtQuick
import Quickshell

// Shared, shell-wide UI state. Only one overlay is open at a time.
Singleton {
    id: root

    // Name of the open overlay ("" when none): "launcher", "dashboard",
    // "notifications", "session", "settings".
    property string overlay: ""

    // Dashboard sections, in tab order. The section persists between openings.
    readonly property list<string> dashboardSections: ["overview", "audio", "network", "media", "power", "display", "system"]
    property string dashboardSection: "overview"

    property string settingsCategory: "appearance"

    readonly property bool dashboardOpen: overlay === "dashboard"
    readonly property bool notificationsOpen: overlay === "notifications"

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
