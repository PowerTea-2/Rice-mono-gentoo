pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core

// Session actions. The commands match the previous wlogout layout exactly,
// so behaviour (hyprlock, elogind via loginctl, Hyprland exit) is unchanged.
// No privileged commands: elogind/polkit decide what the user may do.
Singleton {
    id: root

    // key: wlogout's keybind letter, kept for muscle memory.
    // confirm: destructive actions need a second press.
    readonly property var actions: [
        { id: "lock",     label: "Lock",      glyph: Icons.lock, key: "L", confirm: false },
        { id: "logout",   label: "Log out",   glyph: Icons.logout, key: "E", confirm: true },
        { id: "suspend",  label: "Suspend",   glyph: Icons.sleep, key: "U", confirm: false },
        { id: "reboot",   label: "Restart",   glyph: Icons.restart, key: "R", confirm: true },
        { id: "shutdown", label: "Shut down", glyph: Icons.power, key: "S", confirm: true },
    ]

    function run(id: string) {
        switch (id) {
        case "lock":
            // Same as Super+L / wlogout; don't stack a second hyprlock.
            Quickshell.execDetached(["sh", "-c", "pidof hyprlock >/dev/null || exec hyprlock"]);
            break;
        case "logout":
            Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit");
            break;
        case "suspend":
            Quickshell.execDetached(["loginctl", "suspend"]);
            break;
        case "reboot":
            Quickshell.execDetached(["loginctl", "reboot"]);
            break;
        case "shutdown":
            Quickshell.execDetached(["loginctl", "poweroff"]);
            break;
        default:
            console.warn("[mono-slate] unknown session action:", id);
        }
    }
}
