#!/usr/bin/env bash
# Runs plasma/menus.sh against stand-ins for dbus-send (KWin, kglobalaccel),
# kreadconfig6 and kwriteconfig6 in a throwaway home, and checks what it does:
# --check, apply, apply again, a step-by-step --revert back to the start, and
# the cases where it must leave Meta alone or stop.
set -uo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf -- "$T"' EXIT
mkdir -p "$T/bin"
fail=0

# ── Stand-ins ────────────────────────────────────────────────────────────
cat > "$T/bin/kconf" <<'EOF'
#!/usr/bin/env python3
"""kreadconfig6 / kwriteconfig6 on plain INI files."""
import os
import sys

args, mode = sys.argv[1:], os.path.basename(sys.argv[0])
opts, rest, i = {}, [], 0
while i < len(args):
    if args[i] in ("--file", "--group", "--key", "--default"):
        opts[args[i]] = args[i + 1]
        i += 2
    elif args[i] in ("--delete", "--notify"):
        opts[args[i]] = True
        i += 1
    else:
        rest.append(args[i])
        i += 1
path = os.path.join(os.environ["XDG_CONFIG_HOME"], opts["--file"])
lines = open(path).read().splitlines() if os.path.exists(path) else []
group, key = opts["--group"], opts["--key"]
cur = idx = start = None
for n, line in enumerate(lines):
    if line.startswith("["):
        cur = line[1:-1]
    if cur == group:
        start = n if start is None else start
        if line.startswith(key + "="):
            idx = n
if mode == "kreadconfig6":
    print(lines[idx].split("=", 1)[1] if idx is not None else opts.get("--default", ""))
    sys.exit(0)
if opts.get("--delete"):
    if idx is not None:
        del lines[idx]
elif idx is not None:
    lines[idx] = f"{key}={rest[0]}"
elif start is not None:
    lines.insert(start + 1, f"{key}={rest[0]}")
else:
    lines += [f"[{group}]", f"{key}={rest[0]}"]
open(path, "w").write("\n".join(lines) + "\n")
EOF
cat > "$T/bin/dbus-send" <<'EOF'
#!/usr/bin/env python3
"""The bus: NameHasOwner, KWin.reconfigure, and kglobalaccel's shortcut() and
setForeignShortcut(), which, like kglobalaccel, drops keys another action
holds. STUB_DOWN names services that aren't running; STUB_REFUSE makes it
refuse new keys for KRunner."""
import json
import os
import sys

pos = [a for a in sys.argv[1:] if not a.startswith("--")]
method, state = pos[1], os.environ["STUB_STATE"]
keys = json.load(open(state))


def arr(arg, kind):
    body = arg.split(f"array:{kind}:", 1)[1]
    return body.split(",") if body else []


if method.endswith("NameHasOwner"):
    up = pos[2].split(":", 1)[1] not in os.environ.get("STUB_DOWN", "").split()
    print(f"   boolean {str(up).lower()}")
elif method == "org.kde.KWin.reconfigure":
    open(os.environ["STUB_STATE"] + ".reconfigured", "a").write("x")
elif method == "org.kde.KGlobalAccel.shortcut":
    aid = arr(pos[2], "string")
    assert len(aid) == 4, aid
    print("   array [")
    for k in keys.get("|".join(aid[:2]), []):
        print(f"      int32 {k}")
    print("   ]")
elif method == "org.kde.KGlobalAccel.setForeignShortcut":
    aid = arr(pos[2], "string")
    assert len(aid) == 4, aid
    name, new = "|".join(aid[:2]), [int(k) for k in arr(pos[3], "int32")]
    if name in keys:
        taken = {k for n, ks in keys.items() if n != name for k in ks}
        if os.environ.get("STUB_REFUSE") and "krunner" in name:
            taken |= set(new) - set(keys[name])
        keys[name] = [k for k in new if k not in taken]
        json.dump(keys, open(state, "w"))
else:
    sys.exit(f"unexpected call: {sys.argv[1:]}")
EOF
chmod +x "$T/bin/kconf" "$T/bin/dbus-send"
ln -s kconf "$T/bin/kreadconfig6"
ln -s kconf "$T/bin/kwriteconfig6"
printf '#!/bin/sh\n' > "$T/bin/krunner"
chmod +x "$T/bin/krunner"

# Alt+F1, Meta / Alt+Space, Alt+F2, Search
LAUNCHER_KEYS='[150994992, 16777250]'
KRUNNER_KEYS='[134217760, 150994993, 16777399]'

reset() {  # [launcher keys] [krunner keys]
    rm -rf "${T:?}/home" "$T/state.json"*
    mkdir -p "$T/home/.config"
    printf '[TabBox]\nLayoutName=org.kde.breeze.desktop\n\n[Plugins]\nblurEnabled=true\n' \
        > "$T/home/.config/kwinrc"
    printf '{"plasmashell|activate application launcher": %s, "org.kde.krunner.desktop|_launch": %s}' \
        "${1:-$LAUNCHER_KEYS}" "${2:-$KRUNNER_KEYS}" > "$T/state.json"
}

run() {
    PATH="$T/bin:$PATH" HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config" \
        XDG_DATA_HOME="$T/home/.local/share" XDG_STATE_HOME="$T/home/.local/state" \
        STUB_STATE="$T/state.json" "$REPO/plasma/menus.sh" "$@" 2>&1
}

shortcuts() { python3 -c 'import json, sys; d = json.load(open(sys.argv[1])); print(*d.values())' "$T/state.json"; }
setting() { PATH="$T/bin:$PATH" XDG_CONFIG_HOME="$T/home/.config" kreadconfig6 --file "$1" --group "$2" --key "$3"; }

check() {  # description; passes if the command just before it succeeded
    local rc=$?
    if ((rc == 0)); then echo "  ok    $1"; else echo "  FAIL  $1"; fail=1; fi
}

SWITCHER="$T/home/.local/share/kwin/tabbox/org.monoslate.switcher"

echo "plasma/menus.sh"
reset
out="$(run --check)"
check "--check runs"
grep -q 'Meta  Application Launcher -> KRunner' <<<"$out"; check "--check plans to move Meta"
grep -q 'Application Launcher keys  Alt+F1 Meta' <<<"$out"; check "--check names the keys"
[[ ! -e "$T/home/.local" && "$(shortcuts)" == "$LAUNCHER_KEYS $KRUNNER_KEYS" ]]
check "--check changes nothing"

out="$(run)"
check "apply runs"
[[ "$(shortcuts)" == "[150994992] [134217760, 150994993, 16777399, 16777250]" ]]
check "Meta moved to KRunner; the launcher keeps Alt+F1"
[[ "$(setting kwinrc TabBox LayoutName)" == org.monoslate.switcher
   && "$(setting kwinrc TabBoxAlternative LayoutName)" == org.monoslate.switcher ]]
check "both switchers set to org.monoslate.switcher"
[[ "$(setting krunnerrc General FreeFloating)" == true ]]; check "KRunner centred"
[[ -f "$SWITCHER/metadata.json" && -f "$SWITCHER/contents/ui/main.qml" && -f "$SWITCHER/contents/ui/Tokens.qml" ]]
check "switcher package installed"
[[ -e "$T/state.json.reconfigured" ]]; check "KWin reconfigured"

printf '\n[Effect-blur]\nBlurStrength=8\n' >> "$T/home/.config/kwinrc"   # changed in the meantime
sleep 1
out="$(run)"
check "apply again runs"
grep -q 'already opens KRunner' <<<"$out"; check "apply again leaves Meta where it is"
[[ "$(shortcuts)" == "[150994992] [134217760, 150994993, 16777399, 16777250]" ]]
check "apply again changes no shortcuts"

out="$(run --revert)"
check "first --revert runs"
grep -q '1 earlier run(s) left' <<<"$out"; check "first --revert says one run is left"
out="$(run --revert)"
check "second --revert runs"
[[ "$(shortcuts)" == "$LAUNCHER_KEYS $KRUNNER_KEYS" ]]; check "shortcuts back as they were"
[[ "$(setting kwinrc TabBox LayoutName)" == org.kde.breeze.desktop
   && -z "$(setting kwinrc TabBoxAlternative LayoutName)"
   && -z "$(setting krunnerrc General FreeFloating)" ]]
check "settings back as they were"
[[ "$(setting kwinrc Effect-blur BlurStrength)" == 8 ]]; check "later changes to kwinrc kept"
[[ ! -e "$SWITCHER" ]]; check "switcher package removed"
run --revert >/dev/null
[[ $? == 1 ]]; check "third --revert finds nothing to undo"

reset
STUB_REFUSE=1 run | grep -q "didn't take Meta"; check "warns when kglobalaccel refuses Meta"
[[ "$(shortcuts)" == "$LAUNCHER_KEYS $KRUNNER_KEYS" ]]; check "then the launcher keeps Meta"

reset '[285212706]'
run | grep -q "Meta is the Application Launcher's only shortcut"
check "Meta left alone when it's the launcher's only key"
[[ "$(shortcuts)" == "[285212706] $KRUNNER_KEYS" ]]; check "no shortcut changed"

reset '[150994992]'
run --check | grep -q "Meta isn't on the Application Launcher"; check "Meta left alone when it's been moved"

reset
STUB_DOWN=org.kde.KWin run >/dev/null
[[ $? == 1 && ! -e "$T/home/.local" && "$(setting kwinrc TabBox LayoutName)" == org.kde.breeze.desktop ]]
check "stops before changing anything outside Plasma"

exit $fail
