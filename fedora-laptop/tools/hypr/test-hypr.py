#!/usr/bin/env python3
"""Behaviour checks for the laptop's Hyprland config (dotfiles/hypr), run
against validate-lua.py's stub `hl`: what each gesture posts or does, the lid
and power key, the scratchpad, autostart, and that every helper a bind runs
from ~/.local/bin is a script in bin/.

usage: test-hypr.py        (needs `pip install lupa`)
"""
import importlib.util, re, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
LAPTOP = HERE.parent.parent
CONFIG = LAPTOP / "dotfiles" / "hypr"

spec = importlib.util.spec_from_file_location("validate_lua", HERE / "validate-lua.py")
V = importlib.util.module_from_spec(spec)
spec.loader.exec_module(V)

failures = 0


def check(cond, what):
    global failures
    if cond:
        print(f"ok      {what}")
    else:
        failures += 1
        print(f"FAIL    {what}")


def fresh(external=False):
    h = V.HyprLua(CONFIG, external=external)
    h.load(CONFIG / "hyprland.lua")
    return h


def posted(h):
    """mono-slate gesture events dispatched since the log was cleared."""
    out = []
    for entry in h.log:
        if entry[0] == "dispatch" and entry[1] == "event":
            name, phase, value = entry[2][0].split(":")[2:]
            out.append((name, phase, float(value)))
    return out


def execs(h):
    return [e[1] for e in h.log if e[0] == "exec"] + \
           [e[2][0] for e in h.log if e[0] == "dispatch" and e[1] == "exec_cmd"]


h = fresh()
check(not h.errors, "config loads without errors" + ("" if not h.errors else ": " + "; ".join(h.errors)))

# ── Gestures ────────────────────────────────────────────────────────────────
kinds = {(g["fingers"], g["direction"], tuple(sorted(g["mods"]))): g for g in h.gestures}
check(kinds.get((4, "HORIZONTAL", ()), {}).get("action") == "workspace", "4 fingers sideways: workspaces")
check(kinds.get((4, "PINCH_IN", ()), {}).get("action") == "fullscreen"
      and kinds[(4, "PINCH_IN", ())]["mode"] == "maximize", "4 fingers spread: maximize")
check(kinds.get((4, "DOWN", ("SUPER",)), {}).get("action") == "close", "Super + 4 down: close")

h.log.clear()
h.swipe(4, 0, 300)
ev = posted(h)
check(ev and ev[0] == ("dashboard", "begin", 0.0) and ev[-1][:2] == ("dashboard", "commit"),
      f"4 fingers down posts dashboard begin … commit ({len(ev)} events)")
progress = [v for n, p, v in ev if p == "progress"]
check(progress == sorted(progress) and progress[-1] == 1.0 and 0 < progress[0] < 0.3,
      "dashboard progress rises from the first step to 1")

h.log.clear()
h.swipe(4, 0, 40)
check(posted(h)[-1][:2] == ("dashboard", "cancel"), "a short swipe down cancels (under 30 %)")

h.log.clear()
h.swipe(4, 0, 300, cancelled=True)
check(posted(h)[-1][:2] == ("dashboard", "cancel"), "a swipe libinput cancels doesn't commit")

h.log.clear()
h.swipe(4, 0, -300)
ev = posted(h)
check(ev[0] == ("overview", "begin", 0.0) and ev[-1][:2] == ("overview", "commit"), "4 fingers up posts overview")

h.log.clear()
h.pinch(4, 0.5)
ev = posted(h)
progress = [v for n, p, v in ev if p == "progress"]
check(ev[0][:2] == ("launcher", "begin") and ev[-1][:2] == ("launcher", "commit"), "4 fingers pinch posts launcher")
check(progress and progress[0] < 0.1, f"pinch progress starts near 0 (first {progress[0] if progress else None})")

h.log.clear()
h.pinch(4, 0.86)
check(posted(h)[-1][:2] == ("launcher", "cancel"), "a slight pinch cancels")

h.log.clear()
h.pinch(4, 1.6)
check(("gesture", "fullscreen", "maximize") in h.log, "spreading runs Hyprland's maximize gesture")

h.log.clear()
h.swipe(4, -300, 0)
check(("gesture", "workspace", None) in h.log and not posted(h), "4 fingers sideways is Hyprland's workspace swipe")

h.log.clear()
h.swipe(4, -300, 0, mods="SUPER")
moves = [e for e in h.log if e[0] == "dispatch" and e[1] == "window.move"]
check(moves and moves[0][2][0] == {"workspace": "r+1", "follow": True}, "Super + fingers left takes the window to the next workspace")
h.log.clear()
h.swipe(4, 300, 0, mods="SUPER")
moves = [e for e in h.log if e[0] == "dispatch" and e[1] == "window.move"]
check(moves and moves[0][2][0]["workspace"] == "r-1", "Super + fingers right: previous workspace")
h.log.clear()
h.swipe(4, -30, 0, mods="SUPER")
check(not [e for e in h.log if e[0] == "dispatch"], "a short Super swipe moves nothing")

# ── Panel scale ("fit") ─────────────────────────────────────────────────────
def panel_scale(h, name="eDP-1"):
    rules = [e[1] for e in h.log if e[0] == "monitor" and e[1].get("output") == name]
    return rules[-1].get("scale") if rules else None


check(panel_scale(fresh()) == "1.5", "reload: the 14-inch 2.8K panel gets 1.5 (Hyprland's auto: 2)")
for (w, ht, mmw, mmh), want, what in (
        ((2880, 1800, 302, 189), "1.5", "14-inch 2880 x 1800"),
        ((2880, 1620, 309, 174), "1.5", "14-inch 2880 x 1620"),
        ((2560, 1600, 302, 189), "1.25", "14-inch 2560 x 1600"),
        ((3840, 2400, 345, 215), "2", "16-inch 3840 x 2400"),
        ((1920, 1080, 344, 194), "1", "15.6-inch 1080p")):
    h.log.clear()
    h.fire("monitor.added", {"name": "eDP-1", "width": w, "height": ht, "physical_width": mmw,
                             "physical_height": mmh, "enabled": True})
    check(panel_scale(h) == want, f"panel added, {what}: scale {want}")
h.log.clear()
h.fire("monitor.added", {"name": "eDP-2", "width": 2880, "height": 1800, "physical_width": 302,
                         "physical_height": 189, "enabled": True})
check(panel_scale(h, "eDP-2") == "1.5", "a panel on another eDP connector is fitted too")
h.log.clear()
h.fire("monitor.added", {"name": "eDP-3", "width": 1920, "height": 1200, "physical_width": 0,
                         "physical_height": 0, "enabled": True})
check(panel_scale(h, "eDP-3") == "auto", "panel size unknown: Hyprland's auto")
h.log.clear()
h.fire("monitor.added", {"name": "HDMI-A-1", "width": 3840, "height": 2160, "physical_width": 597,
                         "physical_height": 336, "enabled": True})
check(not [e for e in h.log if e[0] == "monitor"], "external screens keep Hyprland's auto")
h.fire("monitor.added", {"name": "eDP-1", "width": 2880, "height": 1800, "physical_width": 302,
                         "physical_height": 189, "enabled": True})

# ── Lid ─────────────────────────────────────────────────────────────────────
lid = "switch:on:Lid Switch"
h.log.clear()
h.press(lid)
check(any("hyprlock" in c for c in execs(h)) and not [e for e in h.log if e[0] == "monitor"],
      "lid closed, no external screen: lock")

d = fresh(external=True)
d.log.clear()
d.press(lid)
rules = [e[1] for e in d.log if e[0] == "monitor"]
check(rules and rules[-1]["output"] == "eDP-1" and rules[-1]["disabled"] is True and not execs(d),
      "lid closed with an external screen: panel off, no lock")
# A disabled output may not report its size: the scale fitted before is kept.
d.monitors[0].update(enabled=False, width=0, height=0)
d.log.clear()
d.press("switch:off:Lid Switch")
rules = [e[1] for e in d.log if e[0] == "monitor"]
check(rules and rules[-1]["disabled"] is False and rules[-1]["scale"] == "1.5", "lid opened: panel back on with its rule and scale")
check(all(b["opts"].get("locked") for b in h.binds if b["keys"].startswith("switch:")), "lid binds work on the lock screen")

# ── Power key, brightness ───────────────────────────────────────────────────
h.log.clear()
h.press("XF86PowerOff")
check(any("mono-slate-session --power-key" in c and "systemctl suspend" in c for c in execs(h)),
      "power key: session menu, suspend on the lock screen")
for key in ("XF86MonBrightnessUp", "XF86MonBrightnessDown", "XF86KbdBrightnessUp", "XF86KbdBrightnessDown"):
    b = next((b for b in h.binds if b["keys"] == key), None)
    check(b is not None and b["opts"].get("locked") and b["opts"].get("repeating"), f"{key}: locked, repeating")

# ── Autostart ───────────────────────────────────────────────────────────────
h.log.clear()
h.fire("hyprland.start")
started = execs(h)
for what in ("mono-slate-shell autostart", "systemd-inhibit --what=handle-power-key", "hypridle",
             "wl-paste --type text --watch cliphist store", "wl-paste --type image --watch cliphist store",
             "hyprpolkitagent"):
    check(any(what in c for c in started), f"autostart: {what}")
check(not any("waypaper" in c or "awww" in c or "swww" in c for c in started),
      "autostart: no wallpaper program (the shell draws it)")
inhibit = next(c for c in started if "systemd-inhibit" in c)
check('tail --pid="$PPID"' in inhibit and "--mode=block" in inhibit, "power key lock lasts as long as Hyprland")

# ── Scratchpad ──────────────────────────────────────────────────────────────
h.log.clear()
h.press("SUPER + SHIFT + Q")
check(any(c.startswith("ghostty --class=com.monoslate.scratchpad") for c in execs(h)), "Super + Shift + Q launches the scratchpad")
h.windows.append({"class": "com.monoslate.scratchpad", "title": "scratchpad"})
h.log.clear()
h.fire("window.open", {"class": "com.monoslate.scratchpad", "title": "scratchpad"})
h.run_timers()
moved = [e for e in h.log if e[0] == "dispatch" and e[1] == "window.move"]
resized = [e for e in h.log if e[0] == "dispatch" and e[1] == "window.resize"]
check(moved and moved[0][2][0]["workspace"] == "special:mono-slate-terminal", "the scratchpad goes to its special workspace")
# 2880 x 1800 at scale 1.75 → 1645 x 1028 layout pixels; 70 % of that.
check(resized and (resized[0][2][0]["x"], resized[0][2][0]["y"]) == (1152, 720), "the scratchpad is 70 % of the screen")
h.log.clear()
h.press("SUPER + SHIFT + Q")
check([e for e in h.log if e[0] == "dispatch" and e[1] == "workspace.toggle_special"], "pressing again toggles it")

# ── Your settings (~/.config/hypr/user_settings.lua) ────────────────────────
u = V.HyprLua(CONFIG)
u.lua.execute('package.loaded.user_settings = { terminal = "foot", panel = { scale = "1.5" }, lid = "LID0" }')
u.load(CONFIG / "hyprland.lua")
check(not u.errors, "loads with user_settings" + ("" if not u.errors else ": " + "; ".join(u.errors)))
panel = [e[1] for e in u.log if e[0] == "monitor" and e[1].get("output") == "eDP-1"]
check(panel and panel[0].get("scale") == "1.5" and panel[0].get("mode") == "preferred",
      "user_settings changes one panel value, keeps the rest")
u.log.clear()
u.press("SUPER + Q")
check("foot" in execs(u), "user_settings replaces a plain value (terminal)")
u.log.clear()
u.fire("monitor.added", {"name": "eDP-1", "width": 2880, "height": 1800, "physical_width": 302,
                         "physical_height": 189, "enabled": True})
check(not [e for e in u.log if e[0] == "monitor"], "a scale of your own isn't refitted when the panel appears")
a2 = V.HyprLua(CONFIG)
a2.lua.execute('package.loaded.user_settings = { panel = { scale = "auto" } }')
a2.load(CONFIG / "hyprland.lua")
check(panel_scale(a2) == "auto", "scale = \"auto\" hands it to Hyprland")
check(any(b["keys"] == "switch:on:LID0" for b in u.binds), "user_settings renames the lid switch")

# ── Cursor ──────────────────────────────────────────────────────────────────
import os, tempfile


def cursor_env(home):
    saved = os.environ.get("HOME")
    os.environ["HOME"] = home
    try:
        c = V.HyprLua(CONFIG)
        c.load(CONFIG / "hyprland.lua")
    finally:
        os.environ["HOME"] = saved
    return {e[1]: e[2] for e in c.log if e[0] == "env"}


with tempfile.TemporaryDirectory() as home:
    check(cursor_env(home).get("XCURSOR_THEME") != "MonoSlate", "cursor theme not linked: not asked for")
    os.makedirs(home + "/.icons")
    os.symlink(LAPTOP.parent / "dotfiles" / "icons" / "MonoSlate", home + "/.icons/MonoSlate")
    env = cursor_env(home)
    check(env.get("XCURSOR_THEME") == "MonoSlate" and env.get("XCURSOR_SIZE") == "24",
          "linked by install.sh: the MONO SLATE cursors, size 24")
check(h.values.get("cursor.enable_hyprcursor") is False, "hyprcursor off, so the XCursor theme is the one drawn")
check(h.values.get("decoration.blur.enabled") is True and h.values.get("decoration.active_opacity") == 1.0,
      "blur on for what's see-through (Ghostty), windows themselves opaque")

# ── Overview from the keyboard ──────────────────────────────────────────────
h.log.clear()
h.press("SUPER + O")
check("qs -c mono-slate ipc call overview toggle" in execs(h), "Super + O toggles the overview")

# ── Helpers the binds run exist in bin/ ─────────────────────────────────────
h.log.clear()
for b in h.binds:
    h.press(b["keys"])
h.fire("hyprland.start")
helpers = set()
for c in execs(h):
    helpers |= set(re.findall(r"\.local/bin/([\w-]+)", c))

# Every `qs … ipc call <target> <function>` a bind runs exists in ShellIpc.qml.
ipc_src = (LAPTOP / "quickshell" / "mono-slate" / "ShellIpc.qml").read_text()
handlers = {}
for block in re.split(r"\bIpcHandler\s*\{", ipc_src)[1:]:
    target = re.search(r'target:\s*"([\w-]+)"', block)
    if target:
        handlers[target.group(1)] = set(re.findall(r"function\s+(\w+)\s*\(", block))
calls = {m for c in execs(h) for m in re.findall(r"ipc call (\w+) (\w+)", c)}
unknown = sorted(f"{t} {f}" for t, f in calls if f not in handlers.get(t, ()))
check(calls and not unknown, f"every shell IPC call a bind makes exists ({len(calls)} used)" + (f", unknown: {unknown}" if unknown else ""))
missing = sorted(n for n in helpers if not (LAPTOP / "bin" / n).exists())
check(helpers and not missing, f"every ~/.local/bin helper is in bin/ ({len(helpers)} used)" + (f", missing: {missing}" if missing else ""))
check(not h.errors, "every bind runs without errors" + ("" if not h.errors else ": " + "; ".join(h.errors)))

print("test-hypr:", "ok" if not failures else f"{failures} failure(s)")
sys.exit(1 if failures else 0)
