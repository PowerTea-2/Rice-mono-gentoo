#!/usr/bin/env python3
"""Run a MONO SLATE Hyprland Lua module against a stub `hl` that enforces the
argument rules of Hyprland v0.57.2's Lua bindings (from its source):
gradient tables, curve points, spring limits, animation leaves and styles,
layer-rule effects and bind options. Needs `pip install lupa`.

usage: validate-lua.py <module.lua>
"""
import re, sys
from lupa import LuaRuntime

LEAVES = {"global", "windows", "layers", "fade", "border", "borderangle", "shadowangle", "glowangle",
          "workspaces", "zoomFactor", "monitorAdded", "layersIn", "layersOut", "windowsIn", "windowsOut",
          "windowsMove", "fadeIn", "fadeOut", "fadeSwitch", "fadeShadow", "fadeGlow", "fadeDim", "fadeLayers",
          "fadeLayersIn", "fadeLayersOut", "fadePopups", "fadePopupsIn", "fadePopupsOut", "fadeDpms",
          "workspacesIn", "workspacesOut", "specialWorkspace", "specialWorkspaceIn", "specialWorkspaceOut"}
LAYER_EFFECTS = {"no_anim", "blur", "blur_popups", "ignore_alpha", "dim_around", "xray", "animation", "order",
                 "above_lock", "no_screen_share"}
BIND_OPTS = {"repeating", "locked", "release", "non_consuming", "auto_consuming", "transparent", "ignore_mods",
             "dont_inhibit", "long_press", "submap_universal", "mouse", "click", "drag", "description", "desc", "device"}
COLOR = re.compile(r"^rgba?\([0-9a-fA-F]{6,8}\)$")
errors, curves = [], set()

def err(msg): errors.append(msg)

def style_ok(leaf, style):   # AnimationManager::styleValidInConfigVar
    if leaf.startswith("window"):
        return style.startswith("slide") or style in ("gnome", "gnomed") or style.startswith("popin")
    if leaf.startswith("workspaces") or leaf.startswith("specialWorkspace"):
        return style in ("slide", "slidevert", "fade") or style.startswith("slide")
    if leaf.endswith("angle"):
        return style in ("loop", "once")
    if leaf.startswith("layers"):
        return style in ("", "fade") or style.startswith("slide") or style.startswith("popin")
    return False

lua = LuaRuntime(unpack_returned_tuples=True)
py = lua.globals()

def check_gradient(path, v):
    if isinstance(v, str):
        if not COLOR.match(v): err(f"{path}: bad color {v!r}")
        return
    cols = v["colors"]
    if cols is None or len(cols) == 0: err(f"{path}: gradient needs non-empty colors")
    else:
        for i in range(1, len(cols) + 1):
            if not COLOR.match(str(cols[i])): err(f"{path}: bad color {cols[i]!r}")
    a = v["angle"]
    if a is not None and not isinstance(a, (int, float)): err(f"{path}: angle must be a number")

# cursor:* options (src/config/values/ConfigValues.cpp) the modules set.
CURSOR_KEYS = {"enable_hyprcursor", "inactive_timeout", "hide_on_key_press", "sync_gsettings_theme",
               "no_hardware_cursors", "use_cpu_buffer"}

def config(t):
    g = t["general"]
    if g is not None and g["col"] is not None:
        for k in ("active_border", "inactive_border"):
            if g["col"][k] is not None: check_gradient(f"general.col.{k}", g["col"][k])
    c = t["cursor"]
    if c is not None:
        for k in c.keys():
            if k not in CURSOR_KEYS: err(f"config: unknown option cursor.{k}")
        if c["enable_hyprcursor"] is not None and not isinstance(c["enable_hyprcursor"], bool):
            err("config: cursor.enable_hyprcursor must be a boolean")

def env(name, value):   # hl.env(name, value): both strings
    if not isinstance(name, str) or not name: err("env: name must be a string")
    if not isinstance(value, str): err(f"env {name}: value must be a string")

def curve(name, t):
    typ = t["type"]
    if typ == "bezier":
        pts = t["points"]
        if pts is None or len(pts) != 2: err(f"curve {name}: need exactly 2 points"); return
        for i in (1, 2):
            p = pts[i]
            if len(p) != 2: err(f"curve {name}: point {i} needs 2 numbers")
            for j in (1, 2):
                if not (-1 <= p[j] <= 2): err(f"curve {name}: coord out of [-1, 2]")
    elif typ == "spring":
        for k in ("mass", "stiffness", "damping"):
            if not isinstance(t[k], (int, float)) or t[k] <= 0.5: err(f"curve {name}: {k} must be > 0.5")
    else: err(f"curve {name}: unknown type {typ}")
    curves.add(name)

def animation(t):
    leaf = t["leaf"]
    if leaf not in LEAVES: err(f"animation: no such leaf {leaf!r}"); return
    if t["enabled"] is False: return
    sp = t["speed"]
    if not isinstance(sp, (int, float)) or not (0 < sp <= 100): err(f"animation {leaf}: speed must be in (0, 100]")
    b, s = t["bezier"], t["spring"]
    if b is None and s is None: err(f"animation {leaf}: bezier or spring required")
    if b is not None and b not in curves and b != "default": err(f"animation {leaf}: no such bezier {b!r}")
    if s is not None and s not in curves: err(f"animation {leaf}: no such spring {s!r}")
    st = t["style"]
    if st is not None and not style_ok(leaf, st): err(f"animation {leaf}: style {st!r} invalid")

def layer_rule(t):
    for k in t.keys():
        if k not in ("name", "match", "enabled") and k not in LAYER_EFFECTS: err(f"layer_rule: unknown effect {k!r}")
    if t["match"] is None: err("layer_rule: match required")
    return lua.table()

def bind(keys, action, opts=None):
    if not isinstance(keys, str) or not keys: err("bind: keys must be a string")
    if action is None: err(f"bind {keys}: missing action")
    if opts is not None:
        for k in opts.keys():
            if k not in BIND_OPTS: err(f"bind {keys}: unknown option {k!r}")
        if opts["mouse"] and (opts["repeating"] or opts["release"] or opts["locked"]): err(f"bind {keys}: mouse is exclusive")

hl = lua.eval("{}")
hl["config"] = config; hl["curve"] = curve; hl["animation"] = animation
hl["layer_rule"] = layer_rule; hl["bind"] = bind; hl["env"] = env
dsp = lua.execute("""
  local function f(name) return function(...) return { dispatcher = name } end end
  return {
    exec_cmd = f("exec_cmd"), focus = f("focus"), layout = f("layout"),
    window = { move = f("move"), resize = f("resize"), drag = f("drag"), center = f("center"),
               close = f("close"), float = f("float"), fullscreen = f("fullscreen"), swap = f("swap") },
    workspace = { toggle_special = f("toggle_special") },
  }""")
hl["dsp"] = dsp
py["hl"] = hl
lua.execute(open(sys.argv[1]).read())
for e in errors: print("ERROR", e)
print("ok" if not errors else f"{len(errors)} error(s)")
sys.exit(1 if errors else 0)
