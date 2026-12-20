-- MONO SLATE OLED
-- Monitors. Nothing is hardcoded to one laptop: preferred mode, automatic
-- placement and a scale worked out from the panel's pixel density, unless
-- settings.lua (or your user_settings.lua) says otherwise.
--
-- Returns panelRule(name, disabled) for laptop.lua (lid).

local S = require("mono_slate.settings")

-- Any monitor without a rule of its own (external screens, projectors).
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

-- ── Panel scale ("fit") ──────────────────────────────────────
-- Hyprland's own "auto" jumps from 1.5 to 2 at 200 pixels per inch, so a
-- 14-inch 2.8K panel lands on 2: 1440 px wide, everything oversized. "fit"
-- aims for 160 pixels per inch after scaling instead, which puts that panel
-- on 1.5 (1920 px wide, the desktop's layout). Only scales that divide
-- the panel into whole pixels count, so Hyprland never has to correct one.
local TARGET_PPI = 160
local SCALES = { 1, 1.25, 1.5, 1.75, 2, 2.25, 2.5, 3 }

local function isPanel(name)
    return name ~= nil and (name == S.panel.output or name:match("^eDP") ~= nil)
end

-- The scale "fit" picks for monitor `m`, or nil when its size is unknown.
local function fitScale(m)
    local w, h = m.width or 0, m.height or 0
    local mmW, mmH = m.physical_width or 0, m.physical_height or 0
    if w <= 0 or h <= 0 or mmW <= 0 or mmH <= 0 then
        return nil
    end
    local ppi = math.sqrt(w * w + h * h) / (math.sqrt(mmW * mmW + mmH * mmH) / 25.4)
    local want = math.max(1, ppi / TARGET_PPI)
    local best
    for _, s in ipairs(SCALES) do
        if (w / s) % 1 == 0 and (h / s) % 1 == 0
            and (best == nil or math.abs(s - want) < math.abs(best - want)) then
            best = s
        end
    end
    return best
end

local function findMonitor(name)
    for _, m in ipairs(hl.get_monitors({ all = true })) do
        if m.name == name then
            return m
        end
    end
    return nil
end

-- The scale to give the panel `name`: settings' number or "auto" as is;
-- "fit" worked out from the monitor (`m`, or looked up) and remembered, so
-- the panel comes back at the same scale after the lid turned it off;
-- Hyprland's "auto" until its size is known.
local fitted = {}

local function panelScale(name, m)
    if S.panel.scale ~= "fit" then
        return S.panel.scale
    end
    m = m or findMonitor(name)
    fitted[name] = (m and fitScale(m)) or fitted[name]
    return fitted[name] and string.format("%g", fitted[name]) or "auto"
end

-- disabled: true, false, or nil to leave it to Hyprland (on).
local function panelRule(name, disabled, m)
    hl.monitor({
        output   = name,
        disabled = disabled,
        mode     = S.panel.mode,
        position = S.panel.position,
        scale    = panelScale(name, m),
    })
end

-- The built-in OLED panel. At login it isn't connected yet when this runs,
-- so "fit" applies once Hyprland adds it (a moment at its default scale
-- first). On a config reload it's here already, and a panel the lid
-- turned off stays off.
local function current(name)
    local m = findMonitor(name)
    panelRule(name, (m ~= nil and not m.enabled) or nil, m)
end

current(S.panel.output)
for _, m in ipairs(hl.get_monitors({ all = true })) do
    if isPanel(m.name) and m.name ~= S.panel.output then
        current(m.name)
    end
end

hl.on("monitor.added", function(m)
    if S.panel.scale == "fit" and isPanel(m.name) then
        panelRule(m.name, false, m)
    end
end)

-- Color: Hyprland treats the panel as sRGB by default, so wide-gamut OLED
-- panels show sRGB content extra saturated. To map colors to the panel's
-- own gamut, add `cm = "edid"` (or "dcip3") to the rule above; EDID data
-- is sometimes inaccurate, so compare before keeping it.

return { panelRule = panelRule }
