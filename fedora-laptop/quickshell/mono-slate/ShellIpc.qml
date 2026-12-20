import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services

// External control surface for Hyprland binds and scripts:
//   qs -c mono-slate ipc call shell    reload | caffeine | diagnostics
//   qs -c mono-slate ipc call launcher toggle | open | close
//   qs -c mono-slate ipc call overview toggle | open | close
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
        target: "overview"

        // Mission Control (Super+O; four fingers up).
        function toggle(): void { ShellState.toggleOverlay("overview"); }
        function open(): void { ShellState.overlay = "overview"; }
        function close(): void { if (ShellState.overlay === "overview") ShellState.closeOverlay(); }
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
        // category: appearance | oled | typography | animation | bar |
        //           launcher | dashboard | overview | notifications | osd |
        //           desktop | media | weather | telemetry | about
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

    // Brightness keys and gestures (bin/mono-slate-brightness falls back to
    // logind directly when the shell isn't running).
    IpcHandler {
        target: "brightness"

        function up(): void { Brightness.stepScreen(1); }
        function down(): void { Brightness.stepScreen(-1); }
        // Perceptual percent, 0-100.
        function set(percent: real): void { Brightness.setLevel(percent / 100); }
        function get(): int { return Math.round(Brightness.level * 100); }
        function kbdUp(): void { Brightness.stepKbd(1); }
        function kbdDown(): void { Brightness.stepKbd(-1); }
        function kbdCycle(): void { Brightness.cycleKbd(); }
    }

    IpcHandler {
        target: "battery"

        // "54% charging, 1 h 10 min to full"
        function status(): string {
            if (!Battery.available) return "no battery";
            const t = Battery.timeLabel;
            return Battery.percent + "% " + Battery.stateLabel.toLowerCase() + (t !== "" ? ", " + t : "");
        }
        function percent(): int { return Battery.percent; }
    }

    IpcHandler {
        target: "profile"

        function cycle(): void { Profiles.cycle(); }
        function saver(): void { Profiles.toggleSaver(); }
        // power-saver | balanced | performance
        function set(name: string): void {
            const i = ["power-saver", "balanced", "performance"].indexOf(name);
            if (i >= 0) Profiles.set(i);
        }
        function get(): string { return Profiles.label(Profiles.current).toLowerCase(); }
    }

    IpcHandler {
        target: "bluetooth"

        function toggle(): void { BluetoothStatus.toggle(); }
        function status(): string { return BluetoothStatus.label.toLowerCase(); }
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
                `battery           ${Battery.available ? Battery.percent + "% " + Battery.stateLabel.toLowerCase() : "none"}`,
                `backlight         ${Brightness.available ? Brightness.device + " " + Math.round(Brightness.level * 100) + "%" : "none"}${Brightness.kbdAvailable ? ", keyboard " + Brightness.kbdRaw + "/" + Brightness.kbdMax : ""}`,
                `power profile     ${Profiles.available ? Profiles.label(Profiles.current).toLowerCase() : "no daemon"}`,
                `bluetooth         ${BluetoothStatus.label.toLowerCase()}`,
                `oled care         shift ${BurnIn.shifting ? "every " + Config.oled.pixelShiftMinutes + " min" : "off"}, dim ${BurnIn.dimming ? "after " + Config.oled.idleDimSeconds + " s" : "off"}`,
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
