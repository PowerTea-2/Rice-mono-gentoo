-- MONO SLATE OLED
-- Laptop keys: screen and keyboard brightness, lid, power key.

local S = require("mono_slate.settings")
local bin = os.getenv("HOME") .. "/.local/bin/"

local LOCK = "pidof hyprlock >/dev/null || hyprlock"

-- Screen brightness (perceptual steps; the island shows the level)
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(bin .. "mono-slate-brightness up"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(bin .. "mono-slate-brightness down"), { locked = true, repeating = true })

-- Keyboard backlight
hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd(bin .. "mono-slate-brightness kbd up"),    { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd(bin .. "mono-slate-brightness kbd down"),  { locked = true, repeating = true })
hl.bind("XF86KbdLightOnOff",     hl.dsp.exec_cmd(bin .. "mono-slate-brightness kbd cycle"), { locked = true })

-- ── Lid ──────────────────────────────────────────────────────
-- Closing the lid with an external screen connected turns the built-in panel
-- off (clamshell); opening it turns the panel back on. Without one, closing
-- locks the session (logind then suspends, as Fedora does by default).

local function isPanel(name)
    return name ~= nil and name:match("^eDP") ~= nil
end

local function panelMonitor()
    for _, m in ipairs(hl.get_monitors({ all = true })) do
        if isPanel(m.name) then
            return m
        end
    end
    return nil
end

local function externalScreens()
    local count = 0
    for _, m in ipairs(hl.get_monitors()) do
        if not isPanel(m.name) then
            count = count + 1
        end
    end
    return count
end

local function panelRule(name, disabled)
    hl.monitor({
        output   = name,
        disabled = disabled,
        mode     = S.panel.mode,
        position = S.panel.position,
        scale    = S.panel.scale,
    })
end

hl.bind("switch:on:" .. S.lid, function()
    local panel = panelMonitor()
    if panel ~= nil and panel.enabled and externalScreens() > 0 then
        panelRule(panel.name, true)
    else
        hl.exec_cmd(LOCK)
    end
end, { locked = true })

hl.bind("switch:off:" .. S.lid, function()
    local panel = panelMonitor()
    if panel ~= nil and not panel.enabled then
        panelRule(panel.name, false)
    end
end, { locked = true })

-- ── Power key ────────────────────────────────────────────────
-- Fedora's logind powers off the moment the power key is pressed, and on
-- many laptops that key sits right next to Backspace. With powerKeyMenu, a
-- logind "handle-power-key" lock is held for as long as Hyprland runs (the
-- holder watches Hyprland's PID), and the key opens the session menu. On
-- the lock screen, where the menu can't show, it suspends. If the shell
-- isn't running, mono-slate-session falls back to switching off, as before.
if S.powerKeyMenu then
    hl.bind("XF86PowerOff",
        hl.dsp.exec_cmd("if pidof hyprlock >/dev/null; then systemctl suspend; else "
            .. bin .. "mono-slate-session --power-key; fi"),
        { locked = true })

    hl.on("hyprland.start", function()
        -- $PPID of this shell is Hyprland: the lock ends with the session.
        hl.exec_cmd('systemd-inhibit --what=handle-power-key --who="MONO SLATE" '
            .. '--why="Power key opens the session menu" --mode=block '
            .. 'tail --pid="$PPID" -f /dev/null')
    end)
end
