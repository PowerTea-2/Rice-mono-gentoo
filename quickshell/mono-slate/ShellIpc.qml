import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services

// External control surface:  qs -c mono-slate ipc call shell <function>
// Hyprland binds call these instead of spawning helper scripts.
IpcHandler {
    target: "shell"

    function reload(): void { Quickshell.reload(false); }

    function caffeine(): void { Caffeine.toggle(); }

    // Diagnostics snapshot for `ipc call shell diagnostics`.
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
            `network           ${Network.label}`,
            `caffeine          ${Caffeine.available ? (Caffeine.active ? "on" : "off") : "script unavailable"}`,
            `animations        ${Motion.enabled ? "on x" + Motion.speed : "off"}`,
        ].join("\n");
    }
}
