-- ============================================================
-- MONO SLATE — Hyprland polish
-- Loaded last (require("mono_slate.polish") at the end of hyprland.lua),
-- so it refines appearance/animations without editing those modules.
-- Syntax verified against Hyprland v0.57.2's Lua bindings and
-- example/hyprland.lua.
-- ============================================================

local qs = "qs -c mono-slate ipc call "
local bin = os.getenv("HOME") .. "/.local/bin/"

-- ── Borders: animated graphite ──────────────────────────────
-- A polished-metal sweep: white highlight → greys → near-black and back,
-- slowly rotating (borderangle loop below). Inactive windows get a dim,
-- static charcoal edge so focus reads instantly.
hl.config({
    general = {
        border_size = 2,
        col = {
            active_border = {
                colors = {
                    "rgba(f2f2f2ff)", -- highlight
                    "rgba(9a9a9aff)",
                    "rgba(3a3a3aff)",
                    "rgba(0c0c0cff)", -- deep graphite
                    "rgba(3a3a3aff)",
                    "rgba(9a9a9aff)",
                    "rgba(f2f2f2ff)",
                },
                angle = 45,
            },
            inactive_border = {
                colors = { "rgba(2c2c2cff)", "rgba(161616ff)", "rgba(2c2c2cff)" },
                angle = 45,
            },
        },
    },

    decoration = {
        -- Matches the shell's corner radius (Theme.radius = 6).
        rounding = 6,
    },
})

-- ── Curves: the shell's motion vocabulary ───────────────────
-- Same curves as quickshell/mono-slate/core/Motion.qml, so windows and
-- shell surfaces move alike. The spring is critically damped: no bounce.
hl.curve("ms_enter",    { type = "bezier", points = { {0.05, 0.7}, {0.1, 1}    } })
hl.curve("ms_exit",     { type = "bezier", points = { {0.3, 0},    {0.8, 0.15} } })
hl.curve("ms_standard", { type = "bezier", points = { {0.2, 0},    {0, 1}      } })
hl.curve("ms_linear",   { type = "bezier", points = { {0, 0},      {1, 1}      } })
hl.curve("ms_spring",   { type = "spring", mass = 1, stiffness = 260, damping = 32 })

-- speed is in deciseconds (4 = 400 ms).
hl.animation({ leaf = "windowsIn",          enabled = true, speed = 3.6, spring = "ms_spring",  style = "popin 92%" })
hl.animation({ leaf = "windowsOut",         enabled = true, speed = 1.8, bezier = "ms_exit",    style = "popin 95%" })
hl.animation({ leaf = "windowsMove",        enabled = true, speed = 3.8, spring = "ms_spring" })
hl.animation({ leaf = "fadeIn",             enabled = true, speed = 2.2, bezier = "ms_enter" })
hl.animation({ leaf = "fadeOut",            enabled = true, speed = 1.6, bezier = "ms_exit" })
hl.animation({ leaf = "fadeSwitch",         enabled = true, speed = 2.4, bezier = "ms_standard" })
hl.animation({ leaf = "fadeDim",            enabled = true, speed = 2.4, bezier = "ms_standard" })
hl.animation({ leaf = "workspaces",         enabled = true, speed = 3.4, bezier = "ms_standard", style = "slide" })
hl.animation({ leaf = "specialWorkspace",   enabled = true, speed = 3.0, bezier = "ms_enter",    style = "slidevert" })
hl.animation({ leaf = "border",             enabled = true, speed = 3.0, bezier = "ms_standard" })
-- One full rotation of the gradient every 8 s. A looping border makes
-- Hyprland redraw the focused window's border every frame (a little GPU
-- time, even when idle). For a sweep only when focus changes, use
-- style = "once" with speed = 12.
hl.animation({ leaf = "borderangle",        enabled = true, speed = 80,  bezier = "ms_linear",   style = "loop" })
hl.animation({ leaf = "layersIn",           enabled = true, speed = 2.4, bezier = "ms_enter",    style = "fade" })
hl.animation({ leaf = "layersOut",          enabled = true, speed = 1.6, bezier = "ms_exit",     style = "fade" })

-- The shell animates its own surfaces; don't stack Hyprland's layer
-- animation on top (that was the "double fade").
hl.layer_rule({
    name    = "mono-slate-no-anim",
    match   = { namespace = "^mono-slate-" },
    no_anim = true,
})

-- ── Cursor: MONO SLATE ──────────────────────────────────────
-- dotfiles/icons/MonoSlate (install.sh links it to ~/.icons): white with a
-- black outline, red accents. Hyprland draws it for apps that name a
-- cursor shape and passes it to GTK (gsettings) and XWayland apps.
-- Hyprcursor is off so a hyprcursor theme elsewhere can't take over. Takes
-- effect at the next login; right away: hyprctl setcursor MonoSlate 24
local home = os.getenv("HOME")
local cursorTheme = io.open(home .. "/.icons/MonoSlate/cursors/default", "r")
if cursorTheme then
    cursorTheme:close()
    hl.env("XCURSOR_THEME", "MonoSlate")
    hl.env("XCURSOR_SIZE", "24")
    hl.config({ cursor = { enable_hyprcursor = false } })
end

-- ── Keybinds (additions only; none replace an existing bind) ─
local mod = "SUPER"

-- Shell surfaces
hl.bind(mod .. " + SPACE", hl.dsp.exec_cmd(qs .. "dashboard toggle"))
hl.bind(mod .. " + I",     hl.dsp.exec_cmd(qs .. "settings toggle"))
hl.bind(mod .. " + B",     hl.dsp.exec_cmd(qs .. "launcher wallpapers"))
hl.bind(mod .. " + G",     hl.dsp.exec_cmd(qs .. "gamemode toggle"))
-- Hide notification popups (they stay in the center; SwayNC too)
hl.bind(mod .. " + CTRL + N", hl.dsp.exec_cmd(bin .. "mono-slate-notify hide"))

-- Move windows: Super + Shift + W/A/S/D
hl.bind(mod .. " + SHIFT + W", hl.dsp.window.move({ direction = "up" }))
hl.bind(mod .. " + SHIFT + A", hl.dsp.window.move({ direction = "left" }))
hl.bind(mod .. " + SHIFT + S", hl.dsp.window.move({ direction = "down" }))
hl.bind(mod .. " + SHIFT + D", hl.dsp.window.move({ direction = "right" }))

-- Resize: Super + Ctrl + W/A/S/D (hold to repeat)
hl.bind(mod .. " + CTRL + W", hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true })
hl.bind(mod .. " + CTRL + A", hl.dsp.window.resize({ x = -40, y = 0,   relative = true }), { repeating = true })
hl.bind(mod .. " + CTRL + S", hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true })
hl.bind(mod .. " + CTRL + D", hl.dsp.window.resize({ x = 40,  y = 0,   relative = true }), { repeating = true })

-- Mouse: Super + drag to move, Super + right-drag to resize
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Layout helpers
hl.bind(mod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mod .. " + C", hl.dsp.window.center())
