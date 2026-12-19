-- MONO SLATE OLED
-- Dedicated Ghostty scratchpad terminal (Super + Shift + Q), as on the
-- desktop. Sized to the screen (70 % by 70 %) instead of a fixed 1240 x 760,
-- since laptop panels and scales vary.

local scratchClass = "com.monoslate.scratchpad"
local scratchWorkspace = "mono-slate-terminal"
local scratchSelector = "class:^com[.]monoslate[.]scratchpad$"

local launching = false

local function getScratchpad()
    return hl.get_window(scratchSelector)
end

-- 70 % of the focused monitor, in layout pixels.
local function scratchSize()
    local m = hl.get_active_monitor()
    if m == nil or m.scale == nil or m.scale <= 0 then
        return 1240, 760
    end
    return math.floor(m.width / m.scale * 0.7), math.floor(m.height / m.scale * 0.7)
end

-- Toggle the terminal, launching it on first use.
hl.bind("SUPER + SHIFT + Q", function()
    local window = getScratchpad()

    if window ~= nil then
        hl.dispatch(hl.dsp.workspace.toggle_special(scratchWorkspace))
        return
    end

    if launching then
        return
    end

    launching = true

    hl.dispatch(hl.dsp.exec_cmd(
        "ghostty --class=" .. scratchClass
    ))

    -- Recover if Ghostty fails to create a window.
    hl.timer(function()
        launching = false
    end, {
        timeout = 8000,
        type = "oneshot",
    })
end)

-- Move the newly created terminal into its special workspace.
hl.on("window.open", function(window)
    if window == nil or window.class ~= scratchClass then
        return
    end

    launching = false

    -- Show the special workspace when the terminal is first created.
    hl.dispatch(hl.dsp.window.move({
        window = window,
        workspace = "special:" .. scratchWorkspace,
        follow = true,
    }))

    -- Apply floating and sizing after the workspace move.
    hl.timer(function()
        local terminal = getScratchpad()

        if terminal == nil then
            return
        end

        local w, h = scratchSize()

        hl.dispatch(hl.dsp.window.float({
            window = terminal,
            action = "set",
        }))

        hl.dispatch(hl.dsp.window.resize({
            window = terminal,
            x = w,
            y = h,
            relative = false,
        }))

        hl.dispatch(hl.dsp.window.center({
            window = terminal,
        }))
    end, {
        timeout = 150,
        type = "oneshot",
    })
end)
