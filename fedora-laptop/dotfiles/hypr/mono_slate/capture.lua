-- MONO SLATE OLED
-- Screenshots and screen recording (the desktop's keys)

local bin = os.getenv("HOME") .. "/.local/bin/"

-- Region, full screen, region into the editor
hl.bind("Print",         hl.dsp.exec_cmd(bin .. "mono-slate-capture region"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd(bin .. "mono-slate-capture full"))
hl.bind("CTRL + Print",  hl.dsp.exec_cmd(bin .. "mono-slate-capture edit"))

-- Laptops without a Print key: Super + P (region), Super + Shift + P (full)
hl.bind("SUPER + P",         hl.dsp.exec_cmd(bin .. "mono-slate-capture region"))
hl.bind("SUPER + SHIFT + P", hl.dsp.exec_cmd(bin .. "mono-slate-capture full"))

-- Start / stop recording (the bar shows a timer while it runs)
hl.bind("SUPER + Print", hl.dsp.exec_cmd(bin .. "mono-slate-record"))
