-- MONO SLATE OLED
-- Touchpad gestures, macOS style.
--
--   4 fingers left/right   switch workspace (follows the fingers)
--   4 fingers up           overview
--   4 fingers down         dashboard; closes the overview when it's open
--   4 fingers pinch        launcher
--   4 fingers spread       maximize the window / restore (follows the fingers)
--   3 fingers              drag (input.lua): select text, move windows by
--                          their title bar, drag files
--   Super + 4 left/right   take the window to the next/previous workspace
--   Super + 4 down         close the window (follows the fingers)
--
-- Two-finger scrolling and pinch-to-zoom stay with the apps.
--
-- The shell gestures report as they go: they post
--   custom>>mono-slate:gesture:<name>:<phase>:<value>
-- on Hyprland's event socket (hl.dsp.event), with phase begin, progress
-- (value 0..1), commit or cancel. The shell reads them (Hyprland.rawEvent),
-- so panels can follow the fingers and nothing is spawned per frame.

local S = require("mono_slate.settings")
local G = S.gestures

local function clamp01(v)
    return math.max(0, math.min(1, v))
end

local function post(name, phase, value)
    hl.dispatch(hl.dsp.event(string.format("mono-slate:gesture:%s:%s:%.3f", name, phase, value)))
end

-- Progress between posts; finer steps add events, not smoothness.
local STEP = 0.01

-- A swipe along `axis` ("x" or "y"); `sign` is +1 when travel in the
-- positive direction opens (down, right) and -1 otherwise.
local function shellSwipe(name, axis, sign)
    local travel, sent = 0, -1

    return {
        start = function()
            travel, sent = 0, -1
            post(name, "begin", 0)
        end,
        update = function(e)
            travel = travel + sign * e.delta[axis]
            local p = clamp01(travel / G.distance)
            if math.abs(p - sent) >= STEP then
                sent = p
                post(name, "progress", p)
            end
        end,
        finish = function(e)
            local p = clamp01(travel / G.distance)
            post(name, (not e.cancelled and p >= G.commit) and "commit" or "cancel", p)
        end,
    }
end

-- Fingers closing together: libinput's scale falls from 1 toward 0.
-- Hyprland recognises the pinch once the scale is 0.1 off 1; progress
-- counts from there, so the panel starts closed and follows the fingers.
local function shellPinch(name)
    local from, scale, sent = 1, 1, -1

    local function progress()
        return clamp01((from - scale) / G.pinch)
    end

    return {
        start = function(e)
            from = e.scale or 1
            scale, sent = from, -1
            post(name, "begin", 0)
        end,
        update = function(e)
            scale = e.scale
            local p = progress()
            if math.abs(p - sent) >= STEP then
                sent = p
                post(name, "progress", p)
            end
        end,
        finish = function(e)
            local p = progress()
            post(name, (not e.cancelled and p >= G.commit) and "commit" or "cancel", p)
        end,
    }
end

-- Super + swipe: the active window goes with you, like dragging a window
-- across spaces. Fingers left goes right, as with the plain swipe.
local function carryWindow()
    local dx = 0

    return {
        start = function()
            dx = 0
        end,
        update = function(e)
            dx = dx + e.delta.x
        end,
        finish = function(e)
            if e.cancelled or math.abs(dx) < G.distance * G.commit then
                return
            end
            hl.dispatch(hl.dsp.window.move({ workspace = dx < 0 and "r+1" or "r-1", follow = true }))
        end,
    }
end

local n = G.fingers

hl.gesture({ fingers = n, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = n, direction = "up",         action = shellSwipe("overview", "y", -1) })
hl.gesture({ fingers = n, direction = "down",       action = shellSwipe("dashboard", "y", 1) })
-- "zoomout" is fingers closing together (libinput scale < 1).
hl.gesture({ fingers = n, direction = "zoomout",    action = shellPinch("launcher") })
-- "zoomin" is fingers spreading apart.
hl.gesture({ fingers = n, direction = "zoomin",     action = "fullscreen", mode = "maximize" })

hl.gesture({ fingers = n, direction = "horizontal", mods = "SUPER", action = carryWindow() })
hl.gesture({ fingers = n, direction = "down",       mods = "SUPER", action = "close" })
