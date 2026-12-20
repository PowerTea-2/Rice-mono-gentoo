pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Window and workspace actions (the overview's), as Hyprland dispatches:
// hl.dsp calls with the Lua config, the classic dispatchers otherwise.
// Windows are picked by address (HyprlandToplevel.address: hex, no 0x).
Singleton {
    id: root

    function selector(address: string): string {
        return /^[0-9a-f]+$/.test(address) ? "address:0x" + address : "";
    }
    // A workspace number, or one of Hyprland's names ("emptym": the first
    // empty one on this monitor).
    function workspaceName(ws): string {
        const s = String(ws);
        return /^([0-9]+|empty[mn]*|previous)$/.test(s) ? s : "";
    }

    function focusWindow(address: string) {
        const w = selector(address);
        if (w === "") return;
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ window = "${w}" })` : `focuswindow ${w}`);
    }

    function closeWindow(address: string) {
        const w = selector(address);
        if (w === "") return;
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.window.close({ window = "${w}" })` : `closewindow ${w}`);
    }

    // To another workspace without following it.
    function moveWindow(address: string, ws) {
        const w = selector(address), target = workspaceName(ws);
        if (w === "" || target === "") return;
        Hyprland.dispatch(Hyprland.usingLua
            ? `hl.dsp.window.move({ window = "${w}", workspace = "${target}", follow = false })`
            : `movetoworkspacesilent ${target},${w}`);
    }

    function showWorkspace(ws) {
        const target = workspaceName(ws);
        if (target === "") return;
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = "${target}" })` : `workspace ${target}`);
    }
}
