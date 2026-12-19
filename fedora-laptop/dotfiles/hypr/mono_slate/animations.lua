-- MONO SLATE OLED
-- Motion: the shell's curves (quickshell/mono-slate/core/Motion.qml), so
-- windows and shell surfaces move alike. Same as the desktop's polish
-- module, except the border gradient turns once when focus changes instead
-- of looping: a looping border redraws the focused window's border every
-- frame, which keeps the GPU awake on battery.

hl.curve("ms_enter",    { type = "bezier", points = { {0.05, 0.7}, {0.1, 1}    } })
hl.curve("ms_exit",     { type = "bezier", points = { {0.3, 0},    {0.8, 0.15} } })
hl.curve("ms_standard", { type = "bezier", points = { {0.2, 0},    {0, 1}      } })
hl.curve("ms_linear",   { type = "bezier", points = { {0, 0},      {1, 1}      } })
-- Critically damped: no bounce.
hl.curve("ms_spring",   { type = "spring", mass = 1, stiffness = 260, damping = 32 })

-- speed is in deciseconds (4 = 400 ms).
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 3.6, spring = "ms_spring",  style = "popin 92%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 1.8, bezier = "ms_exit",    style = "popin 95%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 3.8, spring = "ms_spring" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 2.2, bezier = "ms_enter" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 1.6, bezier = "ms_exit" })
hl.animation({ leaf = "fadeSwitch",       enabled = true, speed = 2.4, bezier = "ms_standard" })
hl.animation({ leaf = "fadeDim",          enabled = true, speed = 2.4, bezier = "ms_standard" })
-- Also the settle after a four-finger workspace swipe.
hl.animation({ leaf = "workspaces",       enabled = true, speed = 3.4, bezier = "ms_standard", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3.0, bezier = "ms_enter",    style = "slidevert" })
hl.animation({ leaf = "border",           enabled = true, speed = 3.0, bezier = "ms_standard" })
hl.animation({ leaf = "borderangle",      enabled = true, speed = 12,  bezier = "ms_standard", style = "once" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 2.4, bezier = "ms_enter",    style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 1.6, bezier = "ms_exit",     style = "fade" })

-- The shell animates its own surfaces; don't stack Hyprland's layer
-- animation on top.
hl.layer_rule({
    name    = "mono-slate-no-anim",
    match   = { namespace = "^mono-slate-" },
    no_anim = true,
})
