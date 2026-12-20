-- MONO SLATE OLED
-- Per-laptop settings, read by the other modules. `tools/probe.sh` prints
-- the values your laptop reports (panel name, lid switch name).
--
-- Don't edit this file to change them (it's in the repo): put only the
-- keys to change in ~/.config/hypr/user_settings.lua, e.g.
--   return { panel = { scale = "1.5" }, gestures = { distance = 200 } }

local S = {
    -- Apps
    terminal = "ghostty",

    -- Built-in panel. Connector names come from `hyprctl monitors all`.
    -- scale: "fit" works one out from the panel's pixel density, about
    -- 160 pixels per inch after scaling (a 14-inch 2.8K panel: 1.5, as
    -- wide as a 1080p screen); "auto" is Hyprland's own (1, 1.5 or 2:
    -- 2 on that panel); or a number ("1.25", "1.5", "2"), larger for
    -- bigger text.
    panel = {
        output   = "eDP-1",
        mode     = "preferred",
        position = "auto",
        scale    = "fit",
    },

    -- Name of the lid switch as libinput reports it (`hyprctl devices`).
    lid = "Lid Switch",

    -- Power key opens the session menu instead of switching the laptop off
    -- at once (holds a logind handle-power-key lock for the session).
    -- Holding the key down still forces power off in firmware.
    powerKeyMenu = true,

    -- Touchpad gestures that drive the shell (overview, dashboard, launcher).
    gestures = {
        fingers  = 4,
        -- Finger travel (touchpad units) for a full open.
        distance = 160,
        -- Fraction of `distance` past which releasing commits.
        commit   = 0.3,
        -- Pinch: how much further the fingers close (drop in libinput's
        -- scale once the pinch is recognised) for a full open.
        pinch    = 0.35,
    },
}

-- Your values over these, key by key (one level into panel and gestures).
local ok, mine = pcall(require, "user_settings")
if ok and type(mine) == "table" then
    for k, v in pairs(mine) do
        if type(v) == "table" and type(S[k]) == "table" then
            for k2, v2 in pairs(v) do S[k][k2] = v2 end
        else
            S[k] = v
        end
    end
end

return S
