#!/usr/bin/env python3
"""Extract the Lua config API of a Hyprland source tree into the JSON that
validate-lua.py checks against: config keys (type, range, named values),
hl.monitor / hl.device / rule fields, bind options, gesture directions and
actions, event names, top-level functions and the hl.dsp dispatchers with
the table fields each one reads.

usage: extract-api.py <hyprland-src> > hyprland-<version>.json
"""
import json, re, sys
from pathlib import Path

root = Path(sys.argv[1])
src = root / "src"


def strip_comments(text):
    """Drop // and /* */ comments (an apostrophe in one would otherwise
    read as a char literal), keeping string and char literals intact."""
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if c == '"' or (c == "'" and re.match(r"'(\\.|[^\\'])'", text[i:i + 4])):
            j = i + 1
            while j < n and text[j] != c:
                j += 2 if text[j] == "\\" else 1
            out.append(text[i:j + 1])
            i = j + 1
        elif text.startswith("//", i):
            i = text.find("\n", i)
            i = n if i < 0 else i
        elif text.startswith("/*", i):
            i = text.find("*/", i) + 2
        else:
            out.append(c)
            i += 1
    return "".join(out)


def read(rel):
    return strip_comments((src / rel).read_text(encoding="utf-8"))


def lua_name(name):  # CConfigManager::luaConfigValueName
    return name.replace(":", ".").replace("-", "_")


def matching(text, start, open_ch="(", close_ch=")"):
    """Index just past the bracket that closes the one at `start`."""
    depth, quote, escaped = 0, None, False
    for i in range(start, len(text)):
        c = text[i]
        if quote:
            if escaped:
                escaped = False
            elif c == "\\":
                escaped = True
            elif c == quote:
                quote = None
            continue
        if c in "\"'":
            quote = c
        elif c == open_ch:
            depth += 1
        elif c == close_ch:
            depth -= 1
            if depth == 0:
                return i + 1
    raise ValueError("unbalanced brackets")


def function_body(text, name):
    m = re.search(r"static int " + re.escape(name) + r"\(lua_State\* L\)\s*\{", text)
    if not m:
        return ""
    return text[m.end() - 1:matching(text, m.end() - 1, "{", "}")]


def number(s):
    s = s.strip().rstrip("FfLlUu")
    try:
        return int(s)
    except ValueError:
        try:
            return float(s)
        except ValueError:
            return None


# ── Config values: MS<Type>("name", "desc", default, {.min, .max, .map}) ─────
def config_values():
    text = read("config/values/ConfigValues.cpp")
    out = {}
    for m in re.finditer(r"MS<\s*(\w+)\s*>\(", text):
        call = text[m.end() - 1:matching(text, m.end() - 1)]
        name = re.match(r'\(\s*"([^"]+)"', call)
        if not name:
            continue
        entry = {"type": m.group(1)}
        for bound in ("min", "max"):
            b = re.search(r"\." + bound + r"\s*=\s*(-?[0-9.]+[fF]?)", call)
            if b and number(b.group(1)) is not None:
                entry[bound] = number(b.group(1))
        mp = re.search(r"\.map\s*=\s*OptionMap\{(.*?)\}\s*\}", call, re.S)
        if mp:
            entry["map"] = re.findall(r'\{\s*"([^"]+)"\s*,', mp.group(1))
        out[lua_name(name.group(1))] = entry
    return out


def device_fields():
    text = read("config/values/ConfigValues.hpp")
    block = re.search(r"CONFIG_DEVICE_VALUE_NAMES\s*=\s*\{(.*?)\};", text, re.S).group(1)
    names = {lua_name(n).rsplit(".", 1)[-1] for n in re.findall(r'"([^"]+)"', block)}
    body = function_body(read("config/lua/bindings/LuaBindingsConfigRules.cpp"), "hlDevice")
    names |= set(re.findall(r'== "(\w+)"', body))
    names |= {"keybinds"}  # SDeviceConfig: emplaced by hand
    return sorted(names)


# ── Desc tables: {"name", []() -> ILuaConfigValue* { return new CLuaConfigX(args); } ...
def desc_table(text, table):
    m = re.search(table + r"\[\]\s*=\s*\{", text)
    if not m:
        raise SystemExit(f"extract-api: {table} not found")
    block = text[m.end() - 1:matching(text, m.end() - 1, "{", "}")]
    out = {}
    for d in re.finditer(r'\{\s*"(\w+)"\s*,\s*\[\]\(\)\s*->\s*ILuaConfigValue\*\s*\{\s*return new CLuaConfig(\w+)\(([^;]*)\);', block):
        entry = {"type": d.group(2)}
        args = [a.strip() for a in d.group(3).split(",")] if d.group(3).strip() else []
        if entry["type"] in ("Int", "Float") and len(args) >= 3:
            lo, hi = number(args[1]), number(args[2])
            if lo is not None: entry["min"] = lo
            if hi is not None: entry["max"] = hi
        out[d.group(1)] = entry
    return out


def match_props():
    text = read("desktop/rule/Rule.cpp")
    return sorted(set(re.findall(r'\{RULE_PROP_\w+,\s*"(\w+)"\}', text)))


# ── hl.bind options, hl.gesture ──────────────────────────────────────────────
def bind_options():
    body = function_body(read("config/lua/bindings/LuaBindingsToplevel.cpp"), "hlBind")
    names = re.findall(r'(?:getBool|readOptString)\("(\w+)"\)', body)
    names += re.findall(r'lua_getfield\(L, optsIdx, "(\w+)"\)', body)
    return sorted(set(names))


def gestures():
    text = read("managers/input/trackpad/TrackpadGestures.cpp")
    fn = text[text.index("CTrackpadGestures::dirForString"):text.index("CTrackpadGestures::stringForDir")]
    directions = {}
    for block in re.finditer(r"if \((.*?)\)\s*return TRACKPAD_GESTURE_DIR_(\w+);", fn, re.S):
        for alias in re.findall(r'lc == "(\w+)"', block.group(1)):
            directions[alias] = block.group(2)
    body = function_body(read("config/lua/bindings/LuaBindingsConfigRules.cpp"), "hlGesture")
    fields = set(re.findall(r'(?:parseTableField\(L, 1, |lua_getfield\(L, 1, |GET_ACTION_STRING\(\w+, )"(\w+)"', body))
    actions = sorted(set(re.findall(r'action == "(\w+)"', body)))
    callbacks = sorted(set(re.findall(r'readCallback\("(\w+)"\)', body)))
    return {"fields": sorted(fields), "directions": directions, "actions": actions, "callbacks": callbacks}


# ── hl.on events, top-level functions ────────────────────────────────────────
def events():
    text = read("config/lua/LuaEventHandler.cpp")
    i = text.index("CLuaEventHandler::knownEvents()")
    block = text[i:text.index("}", text.index("{", text.index("{", i) + 1))]
    return sorted(set(re.findall(r'"([a-z_.]+)"', block)))


def api():
    names = set()
    for f in (src / "config/lua").rglob("*.cpp"):
        names |= set(re.findall(r'Internal::set(?:Mgr)?Fn\(L, (?:\w+, )?"(\w+)"', f.read_text(encoding="utf-8")))
    return sorted(names)


# ── hl.dsp: namespaces, and the table fields each dispatcher reads ───────────
FIELD_CALLS = r'(?:Internal::\w*(?:[Ff]ield|tableOpt)\w*\(L, 1, |lua_getfield\(L, 1, )"(\w+)"'


def dispatchers():
    text = read("config/lua/bindings/LuaBindingsDispatchers.cpp")
    start = text.index("void Internal::registerDispatcherBindings")
    reg = text[start:text.index('lua_setfield(L, -2, "dsp")', start)]
    root_ns, stack = {}, []
    for line in reg.splitlines()[1:]:
        line = line.strip()
        if line.startswith("lua_newtable(L)"):
            stack.append({})
        elif m := re.match(r'Internal::setDispatcherFn\(L, "(\w+)", (\w+), \d+\)', line):
            body = function_body(text, m.group(2))
            fields = set(re.findall(FIELD_CALLS, body))
            # Helpers that read a fixed field (LuaBindingsInternal.cpp).
            if "pushWindowUpval(L, 1)" in body:
                fields.add("window")
            if "tableToggleAction(L, 1)" in body:
                fields.add("action")
            (stack[-1] if len(stack) > 1 else root_ns)[m.group(1)] = sorted(fields)
        elif m := re.match(r'lua_setfield\(L, -2, "(\w+)"\)', line):
            ns = stack.pop()
            root_ns[m.group(1)] = ns
    return root_ns


def animation_leaves():
    text = read("config/shared/animation/AnimationTree.cpp")
    return sorted(set(re.findall(r'createNode\("(\w+)"', text)))


cpp = read("config/lua/bindings/LuaBindingsConfigRules.cpp") + read("config/lua/bindings/LuaBindingsInternal.hpp")
version = (root / "VERSION").read_text().strip() if (root / "VERSION").exists() else "unknown"

json.dump({
    "hyprland": version,
    "config": config_values(),
    "device_fields": device_fields(),
    "monitor_fields": desc_table(cpp, "MONITOR_FIELDS"),
    "window_rule_effects": desc_table(cpp, "WINDOW_RULE_EFFECT_DESCS"),
    "layer_rule_effects": desc_table(cpp, "LAYER_RULE_EFFECT_DESCS"),
    "workspace_rule_fields": desc_table(cpp, "WORKSPACE_RULE_FIELDS"),
    "rule_match": match_props(),
    "bind_options": bind_options(),
    "gesture": gestures(),
    "events": events(),
    "api": api(),
    "dsp": dispatchers(),
    "animation_leaves": animation_leaves(),
}, sys.stdout, indent=1, sort_keys=True)
print()
