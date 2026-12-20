#!/usr/bin/env python3
"""Run a MONO SLATE Hyprland Lua config against a stub `hl` that enforces the
rules of Hyprland's Lua bindings, as extracted from its source by
extract-api.py (hyprland-0.57.2.json): config keys and their types and
ranges, hl.monitor / hl.device / rule fields, bind options and key names,
gesture fields, directions, actions and the "overshadowed" rule, event names
and the table fields each hl.dsp dispatcher reads. Curves and animations
follow the same checks as the desktop's validator.

`require` behaves like Hyprland's safe require: a missing module raises (so
pcall works), an error inside one is reported and returns an empty table.

After loading, the config is exercised: hyprland.start handlers run, every
bind whose action is a Lua function is pressed, every gesture is swiped or
pinched (with an external screen connected and without), and the timers
they start fire, so runtime errors inside callbacks show up too.

usage: validate-lua.py [--api FILE] <hyprland.lua | module.lua>...
Needs `pip install lupa` (Lua 5.5, as Hyprland requires).
"""
import json, re, sys
from pathlib import Path

import lupa
from lupa import LuaRuntime

HERE = Path(__file__).resolve().parent
DEFAULT_API = HERE / "hyprland-0.57.2.json"

COLOR = re.compile(r"^(#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})|0x[0-9a-fA-F]{1,8}"
                   r"|rgba\(\s*[0-9a-fA-F]{8}\s*\)|rgb\(\s*[0-9a-fA-F]{6}\s*\)"
                   r"|rgba?\(\s*\d+\s*,\s*\d+\s*,\s*\d+\s*(,\s*[0-9.]+\s*)?\))$")
# keybinds/Resolver.cpp MODIFIER_NAMES
MODIFIERS = {"SHIFT": "SHIFT", "CAPS": "CAPS", "CTRL": "CTRL", "CONTROL": "CTRL", "ALT": "ALT", "MOD1": "ALT",
             "MOD2": "MOD2", "MOD3": "MOD3", "SUPER": "SUPER", "WIN": "SUPER", "LOGO": "SUPER", "MOD4": "SUPER",
             "META": "SUPER", "MOD5": "MOD5"}
# keybinds/Key.cpp isValidEvent
EVENT_KEYS = re.compile(r"^(catchall|mouse:\d+|switch:.+|mouse_(up|down|left|right))$")
STRING_DSP = {"event", "exec_cmd", "exec_raw", "layout", "submap", "global"}
AXIS = {"UP": "VERTICAL", "DOWN": "VERTICAL", "VERTICAL": "VERTICAL", "LEFT": "HORIZONTAL", "RIGHT": "HORIZONTAL",
        "HORIZONTAL": "HORIZONTAL", "SWIPE": "SWIPE", "PINCH": "PINCH", "PINCH_IN": "PINCH", "PINCH_OUT": "PINCH"}


def keysym_names():
    """Lower-cased keysym names xkb_keysym_from_name accepts, from the X11
    headers (the same names libxkbcommon knows). Empty when not installed:
    key names are then not checked."""
    names = set()
    for header, prefix, out in (("keysymdef.h", "XK_", ""), ("XF86keysym.h", "XF86XK_", "XF86")):
        path = Path("/usr/include/X11") / header
        if path.exists():
            for m in re.finditer(r"#define\s+" + prefix + r"(\w+)\s", path.read_text(errors="replace")):
                names.add((out + m.group(1)).lower())
    return names


def mods_of(text):
    """Modifier set of a gesture's `mods` string (Keybinds::modMaskFromString)."""
    up = (text or "").upper()
    return frozenset(v for k, v in MODIFIERS.items() if k in up)


def sample_monitors(external):
    # A 14-inch 16:10 2.8K panel (physical size in mm, as the EDID reports it).
    panel = {"name": "eDP-1", "description": "Built-in OLED panel", "width": 2880, "height": 1800, "scale": 1.75,
             "physical_width": 302, "physical_height": 189,
             "enabled": True, "focused": True, "x": 0, "y": 0, "refresh_rate": 120.0}
    out = [panel]
    if external:
        out.append({"name": "HDMI-A-1", "description": "External screen", "width": 1920, "height": 1080, "scale": 1.0,
                    "physical_width": 531, "physical_height": 299,
                    "enabled": True, "focused": False, "x": 1646, "y": 0, "refresh_rate": 60.0})
    return out


class HyprLua:
    def __init__(self, config_dir, api=None, external=False):
        self.api = api or json.loads(DEFAULT_API.read_text())
        self.config_dir = Path(config_dir)
        self.errors, self.log = [], []
        self.binds, self.gestures, self.handlers, self.timers = [], [], {}, []
        self.curves, self.monitor_rules, self.submap = {"default"}, {}, ""
        self.values = {}   # config option → the value last set
        self.monitors = sample_monitors(external)
        self.windows = []
        self.keysyms = keysym_names()
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self._install()

    # ── helpers ──────────────────────────────────────────────────────────────
    def err(self, msg):
        self.errors.append(msg)

    def ltype(self, v):
        return lupa.lua_type(v)

    def py(self, v):
        """Lua value → plain Python (tables → dict, or list for sequences)."""
        t = self.ltype(v)
        if t == "table":
            if v["__dsp"] is not None:
                return {"dispatcher": v["__dsp"], "args": self.py(v["__args"])}
            d = {k: self.py(x) for k, x in v.items()}
            if d and all(isinstance(k, int) for k in d) and sorted(d) == list(range(1, len(d) + 1)):
                return [d[i] for i in range(1, len(d) + 1)]
            return d
        if t == "function":
            return "<function>"
        return v

    def table(self, value):
        """Python dict/list → Lua table (recursively)."""
        if isinstance(value, dict):
            return self.lua.table_from({k: self.table(v) for k, v in value.items()})
        if isinstance(value, (list, tuple)):
            return self.lua.table_from([self.table(v) for v in value])
        return value

    def check_value(self, where, typ, v, spec=None):
        """Mirror the Lua config value parsers (config/lua/types/*.cpp)."""
        spec = spec or {}
        lo, hi = spec.get("min"), spec.get("max")
        is_num = isinstance(v, (int, float)) and not isinstance(v, bool)

        def in_range(x):
            if lo is not None and x < lo: self.err(f"{where}: {x} is less than the minimum of {lo}")
            if hi is not None and x > hi: self.err(f"{where}: {x} is more than the maximum of {hi}")

        if typ == "Bool":
            if not (isinstance(v, bool) or (is_num and v in (0, 1))):
                self.err(f"{where}: boolean type requires a bool, or 0/1 (got {v!r})")
        elif typ == "Int":
            if isinstance(v, bool):
                in_range(int(v))
            elif isinstance(v, int):
                in_range(v)
            elif isinstance(v, (str, float)) and spec.get("map"):
                if v not in spec["map"]:
                    self.err(f"{where}: unknown string value {v!r}, acceptable: {', '.join(spec['map'])}")
            else:
                self.err(f"{where}: integer type requires a bool or an integer (got {v!r})")
        elif typ == "Float":
            if isinstance(v, bool):
                in_range(int(v))
            elif is_num:
                in_range(v)
            else:
                self.err(f"{where}: float type requires a number (got {v!r})")
        elif typ == "String":
            if not (isinstance(v, str) or is_num):
                self.err(f"{where}: string type requires a string (got {self.ltype(v) or type(v).__name__})")
        elif typ == "Color":
            if not isinstance(v, str) or not COLOR.match(v):
                self.err(f"{where}: invalid color {v!r}")
        elif typ == "Gradient":
            if isinstance(v, str):
                if not COLOR.match(v): self.err(f"{where}: invalid color {v!r}")
            elif self.ltype(v) == "table":
                cols = v["colors"]
                if self.ltype(cols) != "table" or len(cols) == 0:
                    self.err(f"{where}: gradient table must have a non-empty \"colors\" array")
                else:
                    for i in range(1, len(cols) + 1):
                        if not isinstance(cols[i], str) or not COLOR.match(cols[i]):
                            self.err(f"{where}: invalid gradient color {cols[i]!r}")
                a = v["angle"]
                if a is not None and not isinstance(a, (int, float)):
                    self.err(f"{where}: gradient \"angle\" must be a number")
            else:
                self.err(f"{where}: gradient requires a color string or a table")
        elif typ == "CssGap":
            if is_num:
                in_range(v)
            elif self.ltype(v) == "table":
                for k, x in v.items():
                    if k not in ("top", "right", "bottom", "left"):
                        self.err(f"{where}: unknown css_gap field {k!r}")
                    elif not isinstance(x, (int, float)) or isinstance(x, bool):
                        self.err(f"{where}: css_gap {k} must be a number")
            else:
                self.err(f"{where}: css_gap requires an integer or a table")
        elif typ in ("Vec2", "ExpressionVec2"):
            if not (isinstance(v, str) or self.ltype(v) == "table"):
                self.err(f"{where}: vec2 requires a string or a table")
        elif typ == "FontWeight":
            if not (is_num or isinstance(v, str)):
                self.err(f"{where}: font weight requires a number or a weight name")

    def check_fields(self, where, t, fields, skip=()):
        for k, v in t.items():
            if not isinstance(k, str) or k in skip:
                continue
            if k not in fields:
                self.err(f"{where}: unknown field {k!r}")
            else:
                self.check_value(f"{where}.{k}", fields[k]["type"], v, fields[k])

    def check_match(self, where, t):
        m = t["match"]
        if m is None:
            return
        if self.ltype(m) != "table":
            self.err(f"{where}: match must be a table"); return
        for k, v in m.items():
            if k not in self.api["rule_match"]:
                self.err(f"{where}: unknown match property {k!r}")
            elif not isinstance(v, (str, bool, int, float)):
                self.err(f"{where}: match value for {k!r} must be string, bool, or number")

    # ── hl.* ─────────────────────────────────────────────────────────────────
    def config(self, t):
        if self.ltype(t) != "table":
            self.err("hl.config: argument must be a table"); return
        keys = self.api["config"]

        def walk(prefix, tbl):
            for k, v in tbl.items():
                if not isinstance(k, str):
                    continue
                full = f"{prefix}.{k}" if prefix else k
                if full in keys:
                    self.check_value(full, keys[full]["type"], v, keys[full])
                    self.values[full] = self.py(v)
                elif self.ltype(v) == "table":
                    walk(full, v)
                else:
                    self.err(f"hl.config: unknown config key {full!r}")
        walk("", t)

    def monitor(self, t):
        if self.ltype(t) != "table" or not isinstance(t["output"], str):
            self.err("hl.monitor: 'output' field is required and must be a string"); return
        self.check_fields(f"hl.monitor({t['output']!r})", t, self.api["monitor_fields"], skip=("output",))
        rule = dict(self.monitor_rules.get(t["output"], {}))
        rule.update({k: self.py(v) for k, v in t.items()})
        self.monitor_rules[t["output"]] = rule
        self.log.append(("monitor", rule))

    def device(self, t):
        if self.ltype(t) != "table" or not isinstance(t["name"], str):
            self.err("hl.device: 'name' field is required and must be a string"); return
        for k in t.keys():
            if k not in self.api["device_fields"]:
                self.err(f"hl.device({t['name']!r}): unknown field {k!r}")

    def window_rule(self, t):
        where = f"hl.window_rule({t['name']!r})" if self.ltype(t) == "table" else "hl.window_rule"
        if self.ltype(t) != "table":
            self.err(f"{where}: argument must be a table"); return
        self.check_match(where, t)
        self.check_fields(where, t, self.api["window_rule_effects"], skip=("name", "enabled", "match"))
        return self.lua.table()

    def layer_rule(self, t):
        where = f"hl.layer_rule({t['name']!r})" if self.ltype(t) == "table" else "hl.layer_rule"
        if self.ltype(t) != "table":
            self.err(f"{where}: argument must be a table"); return
        if t["match"] is None:
            self.err(f"{where}: match required")
        self.check_match(where, t)
        self.check_fields(where, t, self.api["layer_rule_effects"], skip=("name", "enabled", "match"))
        return self.lua.table()

    def workspace_rule(self, t):
        if self.ltype(t) != "table" or t["workspace"] is None:
            self.err("hl.workspace_rule: 'workspace' field is required"); return
        self.check_fields("hl.workspace_rule", t, self.api["workspace_rule_fields"], skip=("workspace", "enabled"))
        return self.lua.table()

    def env(self, name, value=None):
        if not isinstance(name, str) or not name:
            self.err("hl.env: first argument (name) must be a non-empty string")
        if not isinstance(value, (str, int, float)) or isinstance(value, bool):
            self.err(f"hl.env({name!r}): second argument (value) must be a string")
        self.log.append(("env", name, value))

    def exec_cmd(self, cmd=None, rules=None):
        if not isinstance(cmd, str) or not cmd:
            self.err("hl.exec_cmd: expected command as first argument"); return
        if rules is not None:
            self.check_fields("hl.exec_cmd rules", rules, self.api["window_rule_effects"])
        self.log.append(("exec", cmd))

    def curve(self, name, t):
        if not isinstance(name, str) or self.ltype(t) != "table":
            self.err("hl.curve: expected (name, table)"); return
        typ = t["type"]
        if typ == "bezier":
            pts = t["points"]
            if self.ltype(pts) != "table" or len(pts) != 2:
                self.err(f"hl.curve({name!r}): need exactly 2 points"); return
            for i in (1, 2):
                p = pts[i]
                if self.ltype(p) != "table" or len(p) != 2:
                    self.err(f"hl.curve({name!r}): point {i} needs 2 numbers"); continue
                for j in (1, 2):
                    if not isinstance(p[j], (int, float)) or not (-1 <= p[j] <= 2):
                        self.err(f"hl.curve({name!r}): coordinate out of [-1, 2]")
        elif typ == "spring":
            for k in ("mass", "stiffness", "damping"):
                if not isinstance(t[k], (int, float)) or t[k] <= 0.5:
                    self.err(f"hl.curve({name!r}): {k} must be > 0.5")
        else:
            self.err(f"hl.curve({name!r}): unknown type {typ!r}")
        self.curves.add(name)

    @staticmethod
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

    def animation(self, t):
        leaf = t["leaf"]
        if leaf not in self.api["animation_leaves"]:
            self.err(f"hl.animation: no such animation leaf {leaf!r}"); return
        if t["enabled"] is False:
            return
        sp = t["speed"]
        if not isinstance(sp, (int, float)) or not (0 < sp <= 100):
            self.err(f"hl.animation({leaf}): speed must be in (0, 100]")
        b, s = t["bezier"], t["spring"]
        if b is None and s is None:
            self.err(f"hl.animation({leaf}): bezier or spring required")
        for c in (b, s):
            if c is not None and c not in self.curves:
                self.err(f"hl.animation({leaf}): no such curve {c!r}")
        st = t["style"]
        if st is not None and not self.style_ok(leaf, st):
            self.err(f"hl.animation({leaf}): style {st!r} invalid")

    def parse_keys(self, keys):
        """Split like parseKeyString; check modifier and key names (CKey)."""
        parts = [p.strip() for p in keys.split("+")]
        if any(not p for p in parts):
            self.err(f"hl.bind {keys!r}: empty key in key list"); return None
        if len({p.lower() for p in parts}) != len(parts):
            self.err(f"hl.bind {keys!r}: repeated key in the key string")
        mods, rest = set(), []
        for p in parts:
            if p in MODIFIERS:
                mods.add(MODIFIERS[p])
            else:
                rest.append(p)
        for k in rest:
            if EVENT_KEYS.match(k) or k.startswith("code:") or not self.keysyms:
                continue
            if k.lower() not in self.keysyms:
                self.err(f"hl.bind {keys!r}: unknown key {k!r}")
        return (frozenset(mods), tuple(sorted(r.lower() for r in rest)))

    def bind(self, keys, action=None, opts=None):
        if not isinstance(keys, str) or not keys:
            self.err("hl.bind: keys must be a string"); return
        norm = self.parse_keys(keys)
        kind = self.ltype(action)
        if not (kind == "function" or (kind == "table" and action["__dsp"] is not None)):
            self.err(f"hl.bind {keys!r}: action must be a dispatcher or a function")
        o = {}
        if opts is not None:
            for k, v in opts.items():
                if k not in self.api["bind_options"]:
                    self.err(f"hl.bind {keys!r}: unknown option {k!r}")
                o[k] = self.py(v)
            release = o.get("release") or o.get("click") or o.get("drag")
            if o.get("click") and o.get("drag"):
                self.err(f"hl.bind {keys!r}: click and drag are exclusive")
            if (o.get("long_press") or release) and o.get("repeating"):
                self.err(f"hl.bind {keys!r}: long_press / release is incompatible with repeat")
            if o.get("mouse") and (o.get("repeating") or release or o.get("locked")):
                self.err(f"hl.bind {keys!r}: mouse is exclusive")
        if norm is not None:
            for b in self.binds:
                if b["norm"] == norm and b["submap"] == self.submap and not o.get("non_consuming"):
                    self.err(f"hl.bind {keys!r}: same keys as {b['keys']!r}")
        self.binds.append({"keys": keys, "norm": norm, "action": action, "opts": o, "submap": self.submap})
        return self.lua.table()

    def gesture(self, t):
        if self.ltype(t) != "table":
            self.err("hl.gesture: expected a table"); return
        g = self.api["gesture"]
        for k in t.keys():
            if k not in g["fields"]:
                self.err(f"hl.gesture: unknown field {k!r}")
        fingers = t["fingers"]
        if isinstance(fingers, bool) or not isinstance(fingers, int) or not (2 <= fingers <= 9):
            self.err(f"hl.gesture: fingers must be an integer from 2 to 9 (got {fingers!r})"); return
        d = t["direction"]
        direction = g["directions"].get(d.lower()) if isinstance(d, str) else None
        if direction is None:
            self.err(f"hl.gesture: invalid direction {d!r}"); return
        action = t["action"]
        kind = self.ltype(action)
        if kind == "table":
            cbs = [c for c in g["callbacks"] if action[c] is not None]
            if not cbs:
                self.err("hl.gesture: action callback table must define start, update or finish")
            for c in action.keys():
                if c not in g["callbacks"]:
                    self.err(f"hl.gesture: unknown action callback {c!r}")
                elif self.ltype(action[c]) != "function":
                    self.err(f"hl.gesture: action.{c} must be a function")
        elif kind != "function" and action not in g["actions"]:
            self.err(f"hl.gesture: unknown action {action!r}"); return
        scale = t["scale"]
        if scale is not None and (not isinstance(scale, (int, float)) or not (0.1 <= abs(scale) <= 10)):
            self.err("hl.gesture: scale must be between -10 and -0.1 or between 0.1 and 10")
        mods = mods_of(t["mods"])
        if action == "unset":
            self.gestures = [x for x in self.gestures if not (x["fingers"] == fingers and x["direction"] == direction and x["mods"] == mods)]
            return
        axis = AXIS[direction]
        for x in self.gestures:   # CTrackpadGestures::addGesture
            if x["fingers"] != fingers or x["mods"] != mods:
                continue
            if x["direction"] in (axis, direction) or (axis in ("VERTICAL", "HORIZONTAL") and x["direction"] == "SWIPE"):
                self.err(f"hl.gesture: overshadowed: previous {x['direction']} shadows new {direction} ({fingers} fingers)")
                return
        self.gestures.append({"fingers": fingers, "direction": direction, "mods": mods, "action": action,
                              "mode": t["mode"]})

    def on(self, event, fn=None):
        if event not in self.api["events"]:
            self.err(f"hl.on: unknown event {event!r}")
        if self.ltype(fn) != "function":
            self.err(f"hl.on({event!r}): callback must be a function"); return
        self.handlers.setdefault(event, []).append(fn)
        return self.lua.table()

    def timer(self, fn, opts=None):
        if self.ltype(fn) != "function" or self.ltype(opts) != "table":
            self.err("hl.timer: expected (function, { timeout, type })"); return
        if not isinstance(opts["timeout"], (int, float)) or opts["timeout"] <= 0:
            self.err("hl.timer: opts.timeout must be a number > 0 (ms)")
        if opts["type"] not in ("repeat", "oneshot"):
            self.err("hl.timer: opts.type must be \"repeat\" or \"oneshot\"")
        self.timers.append(fn)
        return self.lua.table()

    def check_dsp(self, name, *args):
        leaf = self.dsp_fields.get(name)
        short = name.split(".")[-1]
        a = args[0] if args else None
        if short in STRING_DSP and name.count(".") == 0:
            if not isinstance(a, str):
                self.err(f"hl.dsp.{name}: expects a string argument")
        elif leaf and self.ltype(a) == "table":
            for k in a.keys():
                if k not in leaf:
                    self.err(f"hl.dsp.{name}: unknown field {k!r} (reads: {', '.join(leaf)})")

    def dispatch(self, d):
        kind = self.ltype(d)
        if kind == "function":
            d()
        elif kind == "table" and d["__dsp"] is not None:
            self.log.append(("dispatch", d["__dsp"], self.py(d["__args"])))
        else:
            self.err("hl.dispatch: expected a dispatcher or a function")
        return self.lua.table_from({"ok": True})

    # ── queries ──────────────────────────────────────────────────────────────
    def get_monitors(self, opts=None):
        everything = opts is not None and opts["all"]
        return self.table([m for m in self.monitors if everything or m["enabled"]])

    def get_active_monitor(self):
        for m in self.monitors:
            if m["focused"]:
                return self.table(m)
        return None

    def get_window(self, selector):
        if isinstance(selector, str) and selector.startswith("class:"):
            pat = re.compile(selector[6:])
            for w in self.windows:
                if pat.search(w["class"]):
                    return self.table(w)
        return None

    # ── setup ────────────────────────────────────────────────────────────────
    def _install(self):
        lua, g = self.lua, self.lua.globals()
        hl = lua.table()
        for name in ("config", "monitor", "device", "window_rule", "layer_rule", "workspace_rule", "env",
                     "exec_cmd", "curve", "animation", "bind", "gesture", "on", "timer", "dispatch",
                     "get_monitors", "get_active_monitor", "get_window"):
            hl[name] = getattr(self, name)
        hl["version"] = lambda: self.api["hyprland"]
        hl["unbind"] = lambda *a: None
        hl["permission"] = lambda *a: None
        hl["get_config"] = lambda *a: None
        hl["get_current_submap"] = lambda: self.submap
        for name in ("get_active_window", "get_active_workspace", "get_active_special_workspace", "get_urgent_window",
                     "get_last_window", "get_last_workspace", "get_monitor", "get_monitor_at", "get_monitor_at_cursor",
                     "get_workspace", "get_cursor_pos"):
            hl[name] = lambda *a: None
        for name in ("get_windows", "get_workspaces", "get_layers", "get_devices", "get_workspace_windows",
                     "get_loaded_plugins"):
            hl[name] = lambda *a: lua.table()
        hl["is_key_down"] = lambda *a: False

        def define_submap(name, reset_or_fn=None, fn=None):
            body = fn if fn is not None else reset_or_fn
            prev, self.submap = self.submap, name
            if self.ltype(body) == "function":
                body()
            else:
                self.err(f"hl.define_submap({name!r}): expects a function")
            self.submap = prev
        hl["define_submap"] = define_submap
        hl["plugin"] = lua.table_from({"load": lambda *a: None})
        hl["notification"] = lua.table_from({"create": lambda *a: lua.table(), "get": lambda *a: lua.table()})
        hl["layout"] = lua.table_from({"register": lambda *a: None})

        # Dispatchers: hl.dsp.<ns>.<name>(...) returns a marked table.
        self.dsp_fields = {}
        make = lua.eval("""function(check, name)
            return function(...) check(name, ...); return { __dsp = name, __args = { ... } } end
        end""")
        dsp = lua.table()
        for name, fields in self.api["dsp"].items():
            if isinstance(fields, dict):
                ns = lua.table()
                for sub, subfields in fields.items():
                    self.dsp_fields[f"{name}.{sub}"] = subfields
                    ns[sub] = make(self.check_dsp, f"{name}.{sub}")
                dsp[name] = ns
            else:
                self.dsp_fields[name] = fields
                dsp[name] = make(self.check_dsp, name)
        hl["dsp"] = dsp
        g["hl"] = hl

        # package.path like ConfigManager: <config dir>/?.lua;<config dir>/?/init.lua
        d = str(self.config_dir)
        lua.execute(f"package.path = {json.dumps(d + '/?.lua;' + d + '/?/init.lua;')} .. package.path")
        g["__report"] = self.err
        lua.execute("""
            local orig = require
            require = function(name)
                if package.loaded[name] ~= nil then return package.loaded[name] end
                if not package.searchpath(name, package.path) then
                    error("module '" .. tostring(name) .. "' not found", 2)
                end
                local ok, res = pcall(orig, name)
                if ok then return res end
                __report('require("' .. name .. '"): ' .. tostring(res))
                package.loaded[name] = {}
                return package.loaded[name]
            end""")

    # ── running ──────────────────────────────────────────────────────────────
    def load(self, path):
        try:
            self.lua.execute(Path(path).read_text(), name="@" + str(path))
        except lupa.LuaError as e:
            self.err(str(e).splitlines()[0])

    def call(self, what, fn, *args):
        try:
            return fn(*args)
        except lupa.LuaError as e:
            self.err(f"{what}: runtime error: {e}")

    def fire(self, event, *args):
        for fn in self.handlers.get(event, []):
            self.call(f"hl.on({event!r})", fn, *[self.table(a) for a in args])

    def run_timers(self):
        while self.timers:
            fn = self.timers.pop(0)
            self.call("hl.timer callback", fn)

    def press(self, keys):
        norm = self.parse_keys(keys)
        for b in self.binds:
            if b["norm"] == norm:
                a = b["action"]
                if self.ltype(a) == "function":
                    self.call(f"hl.bind {b['keys']!r}", a)
                else:
                    self.log.append(("dispatch", a["__dsp"], self.py(a["__args"])))
                return True
        return False

    def find_gesture(self, fingers, direction, mods=""):
        axis = AXIS[direction]
        m = mods_of(mods)
        for x in self.gestures:   # CTrackpadGestures::gestureUpdate matching
            if x["fingers"] == fingers and x["mods"] == m and x["direction"] in (axis, direction, "SWIPE"):
                return x
        return None

    def swipe(self, fingers, dx, dy, steps=8, mods="", cancelled=False):
        """A swipe of total (dx, dy) touchpad units in `steps` updates."""
        if abs(dx) > abs(dy):
            direction = "LEFT" if dx < 0 else "RIGHT"
        else:
            direction = "UP" if dy < 0 else "DOWN"
        g = self.find_gesture(fingers, direction, mods)
        if g is None:
            return None
        step = {"x": dx / steps, "y": dy / steps}
        ev = lambda phase: {"phase": phase, "direction": direction, "type": "swipe", "time_ms": 0,
                            "fingers": fingers, "delta": step}
        self._drive(g, ev("start"), [ev("update") for _ in range(steps)],
                    {"phase": "end", "direction": direction, "type": "swipe", "time_ms": 0, "cancelled": cancelled})
        return g

    def pinch(self, fingers, scale_to, steps=8, mods="", cancelled=False):
        """A pinch from scale 1 to `scale_to` (< 1: fingers together)."""
        direction = "PINCH_OUT" if scale_to < 1 else "PINCH_IN"
        g = self.find_gesture(fingers, direction, mods)
        if g is None:
            return None
        start = 0.9 if scale_to < 1 else 1.1   # recognised at |scale - 1| >= 0.1
        scales = [start + (scale_to - start) * i / steps for i in range(steps + 1)]
        ev = lambda phase, s: {"phase": phase, "direction": direction, "type": "pinch", "time_ms": 0,
                               "fingers": fingers, "delta": {"x": 0, "y": 0}, "scale": s, "rotation": 0}
        self._drive(g, ev("start", scales[0]), [ev("update", s) for s in scales],
                    {"phase": "end", "direction": direction, "type": "pinch", "time_ms": 0, "cancelled": cancelled})
        return g

    def _drive(self, g, start, updates, end):
        a = g["action"]
        kind = self.ltype(a)
        where = f"hl.gesture({g['fingers']} {g['direction']})"
        if kind == "table":
            if a["start"] is not None: self.call(where + " start", a["start"], self.table(start))
            if a["update"] is not None:
                for u in updates:
                    self.call(where + " update", a["update"], self.table(u))
            if a["finish"] is not None: self.call(where + " finish", a["finish"], self.table(end))
        elif kind == "function":
            self.call(where, a)
        else:
            self.log.append(("gesture", a, self.py(g["mode"])))

    def exercise(self):
        """Run everything the config registered once, to surface runtime errors."""
        self.fire("hyprland.start")
        for b in list(self.binds):
            if self.ltype(b["action"]) == "function":
                self.call(f"hl.bind {b['keys']!r}", b["action"])
        for g in list(self.gestures):
            if g["direction"].startswith("PINCH"):
                self.pinch(g["fingers"], 0.5 if g["direction"] == "PINCH_OUT" else 1.6, mods=" ".join(g["mods"]))
            else:
                dx = {"LEFT": -300, "RIGHT": 300}.get(g["direction"], 0)
                dy = {"UP": -300, "DOWN": 300}.get(g["direction"], 0)
                if g["direction"] in ("HORIZONTAL", "SWIPE"): dx = 300
                if g["direction"] == "VERTICAL": dy = 300
                self.swipe(g["fingers"], dx, dy, mods=" ".join(g["mods"]))
        self.windows.append({"class": "com.monoslate.scratchpad", "title": "scratchpad"})
        self.fire("window.open", {"class": "com.monoslate.scratchpad", "title": "scratchpad"})
        self.run_timers()


def config_dir_for(path):
    """The directory Hyprland would load hyprland.lua from."""
    p = Path(path).resolve().parent
    for d in (p, *p.parents):
        if (d / "hyprland.lua").exists():
            return d
    return p


def main(argv):
    api_path = DEFAULT_API
    if len(argv) > 2 and argv[1] == "--api":
        api_path, argv = Path(argv[2]), [argv[0]] + argv[3:]
    if len(argv) < 2:
        print(__doc__.strip().splitlines()[-2]); return 2
    api = json.loads(api_path.read_text())
    failed = 0
    for path in argv[1:]:
        for external in (False, True):
            h = HyprLua(config_dir_for(path), api, external=external)
            h.load(path)
            h.exercise()
            label = f"{path} ({'external screen' if external else 'panel only'})"
            for e in dict.fromkeys(h.errors):
                print("ERROR", label + ":", e)
            if h.errors:
                failed = 1
            else:
                print("ok   ", label)
    return failed


if __name__ == "__main__":
    sys.exit(main(sys.argv))
