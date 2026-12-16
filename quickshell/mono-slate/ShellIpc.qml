import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services

// External control surface for Hyprland binds and scripts:
//   qs -c mono-slate ipc call shell    reload | caffeine | diagnostics
//   qs -c mono-slate ipc call launcher toggle | open | close
//   qs -c mono-slate ipc show          list everything
Scope {
    IpcHandler {
        target: "launcher"

        function toggle(): void { ShellState.openLauncher("apps"); }
        // Clipboard history (Super+V).
        function clipboard(): void { ShellState.openLauncher("clipboard"); }
        // Wallpaper picker.
        function wallpapers(): void { ShellState.openLauncher("wallpapers"); }
        function open(): void { ShellState.overlay = "launcher"; }
        function close(): void { if (ShellState.overlay === "launcher") ShellState.closeOverlay(); }
    }

    IpcHandler {
        target: "dashboard"

        // section: overview | audio | network | media | power | display | system
        function toggle(): void { ShellState.toggleOverlay("dashboard"); }
        function show(section: string): void { ShellState.showDashboard(section); }
        function close(): void { if (ShellState.dashboardOpen) ShellState.closeOverlay(); }
    }

    IpcHandler {
        target: "notifications"

        // True when the shell owns org.freedesktop.Notifications.
        function active(): bool { return Notifications.serverActive; }
        // Persisted; takes the D-Bus name on enable (SwayNC must be stopped).
        function server(enabled: bool): void { Config.notifications.server = enabled; }
        function toggle(): void { ShellState.toggleOverlay("notifications"); }
        function dnd(): void { Notifications.toggleDnd(); }
        // Hide the popups; they stay in the center (Super+Ctrl+N).
        function hidePopups(): void { Notifications.hideAll(); }
        function clear(): void { Notifications.clearAll(); }
        // Re-check whether SwayNC still holds the name (after stopping it).
        function refresh(): void { Notifications.checkConflict(); }
        // Unread count, for the lock screen info row.
        function unread(): int { return Notifications.unread; }
    }

    IpcHandler {
        target: "session"

        function toggle(): void { ShellState.toggleOverlay("session"); }
        function open(): void { ShellState.overlay = "session"; }
        function close(): void { if (ShellState.overlay === "session") ShellState.closeOverlay(); }
    }

    IpcHandler {
        target: "settings"

        function toggle(): void { ShellState.toggleOverlay("settings"); }
        // category: appearance | typography | animation | bar | launcher |
        //           dashboard | notifications | osd | telemetry | about
        function show(category: string): void {
            ShellState.settingsCategory = category;
            ShellState.overlay = "settings";
        }
    }

    IpcHandler {
        target: "gamemode"

        function toggle(): void { GameMode.toggle(); }
        function enable(): void { GameMode.set(true); }
        function disable(): void { GameMode.set(false); }
        function active(): bool { return GameMode.active; }
    }

    IpcHandler {
        target: "shell"

        function reload(): void { Quickshell.reload(false); }

        function caffeine(): void { Caffeine.toggle(); }

        function diagnostics(): string {
            const now = Date.now();
            const age = t => t > 0 ? (now - t) + "ms" : "never";
            return [
                `pid               ${Quickshell.processId}`,
                `uptime            ${Math.round((now - Quickshell.launchTime.getTime()) / 1000)}s`,
                `config            ${Config.path} (${Config.ready ? "loaded" : "defaults"})`,
                `telemetry mode    ${SystemStats.fast ? "fast" : "idle"}`,
                `cpu sample age    ${age(SystemStats.lastCpuSample)}`,
                `mem sample age    ${age(SystemStats.lastMemSample)}`,
                `gpu device        ${SystemStats.gpuDevice || "none"}`,
                `gpu sample age    ${age(SystemStats.lastGpuSample)}`,
                `audio             ${Audio.ready ? Audio.nodeName(Audio.sink) : "unavailable"}`,
                `network           ${NetworkStatus.label}`,
                `game mode         ${GameMode.active ? "on" : "off"}${GameMode.error ? " (" + GameMode.error + ")" : ""}`,
                `caffeine          ${Caffeine.available ? (Caffeine.active ? "on" : "off") : "script unavailable"}`,
                `layout            ${ShellState.islandMode ? "island" : "classic"} (Settings → Bar → Style)`,
                `animations        ${Motion.enabled ? "on x" + Motion.speed : "off"}`,
                `launcher apps     ${Apps.count}`,
                `notifications     ${Notifications.serverActive ? "server" : "swaync"}, ${Notifications.count} in history${Notifications.dnd ? ", DND" : ""}`,
            ].join("\n");
        }
    }
}
