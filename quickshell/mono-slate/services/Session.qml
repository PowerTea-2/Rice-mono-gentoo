pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Session actions. The commands match the previous wlogout layout exactly,
// so behaviour (hyprlock, elogind via loginctl, Hyprland exit) is unchanged.
// No privileged commands: elogind/polkit decide what the user may do.
Singleton {
    id: root

    // key: wlogout's keybind letter, kept for muscle memory.
    // confirm: destructive actions need a second press.
    readonly property var actions: [
        { id: "lock",     label: "Lock",      glyph: "\uf023", key: "L", confirm: false },
        { id: "logout",   label: "Log out",   glyph: "\uf08b", key: "E", confirm: true },
        { id: "suspend",  label: "Suspend",   glyph: "\uf186", key: "U", confirm: false },
        { id: "reboot",   label: "Restart",   glyph: "\uf01e", key: "R", confirm: true },
        { id: "shutdown", label: "Shut down", glyph: "\uf011", key: "S", confirm: true },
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
