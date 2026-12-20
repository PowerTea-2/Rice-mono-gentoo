-- MONO SLATE OLED
-- Keyboard shortcuts: the desktop's binds, unchanged, so both machines work
-- the same. The touchpad gestures (gestures.lua) cover the common moves;
-- laptop keys (brightness, keyboard light, lid, power) are in laptop.lua.

local S = require("mono_slate.settings")

local mainMod = "SUPER"
local bin = os.getenv("HOME") .. "/.local/bin/"
local qs = "qs -c mono-slate ipc call "

-- Applications
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(S.terminal))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(bin .. "mono-slate-launcher"))

-- Clipboard history (launcher clipboard mode)
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd(bin .. "mono-slate-clipboard"))

-- Session menu
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd(bin .. "mono-slate-session"))

-- Shell surfaces
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd(qs .. "dashboard toggle"))
hl.bind(mainMod .. " + I",     hl.dsp.exec_cmd(qs .. "settings toggle"))
hl.bind(mainMod .. " + B",     hl.dsp.exec_cmd(qs .. "launcher wallpapers"))
hl.bind(mainMod .. " + G",     hl.dsp.exec_cmd(qs .. "gamemode toggle"))
-- Laptop addition: the overview (four fingers up), from the keyboard
hl.bind(mainMod .. " + O",     hl.dsp.exec_cmd(qs .. "overview toggle"))

-- Window management
hl.bind(mainMod .. " + R", hl.dsp.window.close())

hl.bind(mainMod .. " + W", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + A", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + S", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + D", hl.dsp.focus({ direction = "right" }))

hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({
    mode = "fullscreen",
    action = "toggle",
}))

hl.bind(mainMod .. " + T", hl.dsp.window.float({
    action = "toggle",
}))

-- Move windows: Super + Shift + W/A/S/D
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.window.move({ direction = "right" }))

-- Resize: Super + Ctrl + W/A/S/D (hold to repeat)
hl.bind(mainMod .. " + CTRL + W", hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + A", hl.dsp.window.resize({ x = -40, y = 0,   relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + S", hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + D", hl.dsp.window.resize({ x = 40,  y = 0,   relative = true }), { repeating = true })

-- Pointer: Super + drag to move, Super + right-drag to resize. On the
-- touchpad: hold Super and drag with three fingers (or click and drag).
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Layout helpers
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + C", hl.dsp.window.center())

-- Lock
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("pidof hyprlock >/dev/null || hyprlock"))

-- Notifications: center, Do Not Disturb, hide the popups
hl.bind(mainMod .. " + N",          hl.dsp.exec_cmd(bin .. "mono-slate-notify toggle"))
hl.bind(mainMod .. " + SHIFT + N",  hl.dsp.exec_cmd(bin .. "mono-slate-notify dnd"))
hl.bind(mainMod .. " + CTRL + N",   hl.dsp.exec_cmd(bin .. "mono-slate-notify hide"))

-- Volume and microphone (work on the lock screen; volume repeats when held)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(bin .. "mono-slate-media volume-up"),   { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(bin .. "mono-slate-media volume-down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd(bin .. "mono-slate-media volume-mute"), { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd(bin .. "mono-slate-media mic-mute"),    { locked = true })

-- Media
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd(bin .. "mono-slate-media play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd(bin .. "mono-slate-media play-pause"), { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd(bin .. "mono-slate-media next"),       { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd(bin .. "mono-slate-media previous"),   { locked = true })

-- Workspaces 1-10
for i = 1, 10 do
    local key = tostring(i % 10)
    local workspace = tostring(i)

    hl.bind(mainMod .. " + " .. key,            hl.dsp.focus({ workspace = workspace }))
    hl.bind(mainMod .. " + SHIFT + " .. key,    hl.dsp.window.move({ workspace = workspace }))
end

-- Previous workspace
hl.bind(mainMod .. " + TAB", hl.dsp.focus({ workspace = "previous" }))

-- Cycle through open workspaces
hl.bind(mainMod .. " + CTRL + LEFT",  hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + CTRL + RIGHT", hl.dsp.focus({ workspace = "e+1" }))

-- Super + scroll (two fingers on the touchpad) through open workspaces
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
