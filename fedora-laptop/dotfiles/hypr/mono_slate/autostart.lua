-- MONO SLATE OLED
-- Session startup

local bin = os.getenv("HOME") .. "/.local/bin/"

-- Start a program unless this user already runs it.
local function once(name, cmd)
    hl.exec_cmd(string.format('pgrep -u "$(id -u)" -x %s >/dev/null || exec %s', name, cmd or name))
end

hl.on("hyprland.start", function()
    -- The shell: bar, island, notifications, OSD, launcher, dashboard.
    hl.exec_cmd(bin .. "mono-slate-shell autostart")

    -- Idle: dim, screen off, lock, suspend on battery (hypridle.conf).
    once("hypridle")

    -- Clipboard history for the launcher (Super + V).
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- Password prompts (polkit): Hyprland's agent, or GNOME's as a fallback.
    hl.exec_cmd('pgrep -u "$(id -u)" -f "polkit.*agent" >/dev/null || '
        .. 'for a in /usr/libexec/hyprpolkitagent /usr/libexec/polkit-gnome-authentication-agent-1; do '
        .. '[ -x "$a" ] && exec "$a"; done')

    -- Wallpaper: true black (the background color) unless you picked one in
    -- the launcher's wallpaper mode (Super + B), which uses waypaper.
    hl.exec_cmd("command -v waypaper >/dev/null && exec waypaper --restore")
end)
