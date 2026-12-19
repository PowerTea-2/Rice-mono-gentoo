-- MONO SLATE OLED
-- Monitors. Nothing is hardcoded to one laptop: preferred mode, automatic
-- placement and a scale picked from pixel density, unless settings.lua
-- says otherwise for the built-in panel.

local S = require("mono_slate.settings")

-- Any monitor without a rule of its own (external screens, projectors).
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

-- The built-in OLED panel.
hl.monitor({
    output   = S.panel.output,
    mode     = S.panel.mode,
    position = S.panel.position,
    scale    = S.panel.scale,
})

-- Color: Hyprland treats the panel as sRGB by default, so wide-gamut OLED
-- panels show sRGB content extra saturated. To map colors to the panel's
-- own gamut, add `cm = "edid"` (or "dcip3") to the rule above; EDID data
-- is sometimes inaccurate, so compare before keeping it.
