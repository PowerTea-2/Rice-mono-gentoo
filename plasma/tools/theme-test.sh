#!/usr/bin/env bash
# Runs plasma/theme.sh and plasma/sddm.sh against stand-ins for kreadconfig6,
# kwriteconfig6, fc-match and getent in a throwaway home and root (DESTDIR),
# and checks what they do: --check changes nothing, apply, apply again, a
# step-by-step --revert back to the start, and the edge cases (settings that
# were set before, a stale installed theme, a missing font or picture, other
# SDDM config files that win).
# The checks are single-quoted strings that expect() evals later.
# shellcheck disable=SC2016,SC2034,SC2329
set -uo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf -- "$T"' EXIT
mkdir -p "$T/bin"
fail=0
REAL_PYTHON="$(command -v python3)"
REAL_DOTO="$(fc-match -f '%{family}|%{file}' 'Doto:weight=bold' 2>/dev/null || true)"
[[ ",${REAL_DOTO%%|*}," == *",Doto,"* ]] && REAL_DOTO="${REAL_DOTO#*|}" || REAL_DOTO=""

# ── Stand-ins ────────────────────────────────────────────────────────────
cat > "$T/bin/kconf" <<'EOF'
#!/usr/bin/env python3
"""kreadconfig6 / kwriteconfig6 on plain INI files; nested groups are
written [a][b] as KConfig does, absolute --file paths are used as they are."""
import os
import sys

args, mode = sys.argv[1:], os.path.basename(sys.argv[0])
groups, opts, rest, i = [], {}, [], 0
while i < len(args):
    a = args[i]
    if a == "--group":
        groups.append(args[i + 1])
        i += 2
    elif a in ("--file", "--key", "--default", "--type"):
        opts[a] = args[i + 1]
        i += 2
    elif a in ("--delete", "--notify"):
        opts[a] = True
        i += 1
    else:
        rest.append(a)
        i += 1
f = opts["--file"]
path = f if f.startswith("/") else os.path.join(os.environ["XDG_CONFIG_HOME"], f)
with open(os.environ["KCONF_LOG"], "a") as log:
    log.write(f"{mode} {f} {'/'.join(groups)} {opts['--key']} {rest}\n")
header = "".join(f"[{g}]" for g in groups)
lines = open(path).read().splitlines() if os.path.exists(path) else []


def span():
    """(header index, end index) of the group, or (None, None)."""
    h = next((n for n, line in enumerate(lines) if line.strip() == header), None)
    if h is None:
        return None, None
    end = next((n for n in range(h + 1, len(lines)) if lines[n].startswith("[")), len(lines))
    return h, end


h, end = span()
idx = None
if h is not None:
    idx = next((n for n in range(h + 1, end) if lines[n].split("=", 1)[0] == opts["--key"]), None)
if mode == "kreadconfig6":
    print(lines[idx].split("=", 1)[1] if idx is not None else opts.get("--default", ""))
    sys.exit(0)
key = opts["--key"]
if opts.get("--delete"):
    if idx is not None:
        del lines[idx]
    h, end = span()
    if h is not None and not any(line.strip() for line in lines[h + 1:end]):
        del lines[h:end]
elif idx is not None:
    lines[idx] = f"{key}={rest[0]}"
elif h is not None:
    while end > h + 1 and not lines[end - 1].strip():
        end -= 1
    lines.insert(end, f"{key}={rest[0]}")
else:
    if lines and lines[-1].strip():
        lines.append("")
    lines += [header, f"{key}={rest[0]}"]
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path, "w") as out:
    out.write("\n".join(lines) + ("\n" if lines else ""))
EOF
chmod +x "$T/bin/kconf"
ln -s kconf "$T/bin/kreadconfig6"
ln -s kconf "$T/bin/kwriteconfig6"

cat > "$T/bin/fc-match" <<'EOF'
#!/usr/bin/env bash
# fc-match -f FORMAT PATTERN: "family|file" from $FC_MAP (pattern|family|file
# lines); anything else gets a fallback font, as fontconfig does.
printf '%s %s\n' "$HOME" "${XDG_CACHE_HOME:-}" >> "$FC_LOG"
pat="${*: -1}"
while IFS='|' read -r p fam file; do
    [[ $p == "$pat" ]] && { printf '%s|%s\n' "$fam" "$file"; exit 0; }
done < "$FC_MAP"
printf 'DejaVu Sans|/usr/share/fonts/dejavu/DejaVuSans.ttf\n'
EOF
cat > "$T/bin/getent" <<'EOF'
#!/usr/bin/env bash
[[ $1 == passwd && $2 == tester ]] && echo "tester:x:1000:1000::$TEST_HOME:/bin/bash"
EOF
cat > "$T/bin/xdg-user-dir" <<'EOF'
#!/usr/bin/env bash
[[ $1 == PICTURES ]] && echo "$HOME/Pictures"
EOF
mkdir -p "$T/nofonttools"
cat > "$T/nofonttools/python3" <<EOF
#!/usr/bin/env bash
# python3 without fontTools.
[[ "\${1:-}" == -c && "\${2:-}" == *fontTools* ]] && exit 1
[[ "\${1:-}" == -m && "\${2:-}" == fontTools* ]] && exit 1
exec "$REAL_PYTHON" "\$@"
EOF
chmod +x "$T/bin/"* "$T/nofonttools/python3"

export HOME="$T/home" TEST_HOME="$T/home"
export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share" XDG_STATE_HOME="$HOME/.local/state"
export PATH="$T/bin:$PATH" KCONF_LOG="$T/kconf.log" FC_LOG="$T/fc.log" FC_MAP="$T/fc.map"
mkdir -p "$XDG_CONFIG_HOME"
: > "$KCONF_LOG"
: > "$FC_LOG"

ok() { printf '  ok    %s\n' "$1"; }
bad() { printf '  FAIL  %s\n' "$1"; fail=1; }
expect() { if eval "$1"; then ok "$2"; else bad "$2"; fi; }
has() { grep -qF -- "$2" <<<"$1"; }
# cfg FILE GROUP... KEY
cfg() {
    local g
    local -a groups=()
    for g in "${@:2:$#-2}"; do groups+=(--group "$g"); done
    kreadconfig6 --file "$1" "${groups[@]}" --key "${!#}"
}
# Every file under a directory with its checksum, backups left out.
snapshot() {
    (cd "$1" && find . -type f -not -path './.local/state/*' -not -path './var/lib/mono-slate/*' -exec md5sum {} + 2>/dev/null | sort)
}

THEME="$XDG_DATA_HOME/plasma/look-and-feel/org.monoslate.desktop"
SRC_COUNT="$(find "$REPO/plasma/look-and-feel/org.monoslate.desktop" -type f | wc -l)"
PIC="$HOME/Pictures/nothing-dots.png"

# ── theme.sh ─────────────────────────────────────────────────────────────
echo "plasma/theme.sh"
before="$(snapshot "$HOME")"
out="$("$REPO/plasma/theme.sh" --check 2>&1)"
expect '[[ "$(snapshot "$HOME")" == "$before" ]]' "--check changes nothing"
expect 'has "$out" "splash screen  Breeze -> MONO SLATE (org.monoslate.desktop)"' "--check: splash from Plasma's default"
expect 'has "$out" "global theme   org.kde.breeze.desktop -> org.monoslate.desktop"' "--check: global theme"
expect 'has "$out" "lock screen    left alone ($PIC not found)"' "--check: no picture, lock screen left alone"
expect 'has "$out" "Would install $SRC_COUNT files in $THEME"' "--check: package size"

out="$("$REPO/plasma/theme.sh" 2>&1)"; rc=$?
expect '[[ $rc -eq 0 ]]' "apply succeeds"
expect '[[ $(find "$THEME" -type f | wc -l) -eq $SRC_COUNT ]] && diff -rq "$REPO/plasma/look-and-feel/org.monoslate.desktop" "$THEME" >/dev/null' \
    "package installed as in the repo"
expect '[[ $(cfg ksplashrc KSplash Engine) == KSplashQML && $(cfg ksplashrc KSplash Theme) == org.monoslate.desktop ]]' \
    "splash: KSplashQML, org.monoslate.desktop"
expect '[[ $(cfg kdeglobals KDE LookAndFeelPackage) == org.monoslate.desktop ]]' "LookAndFeelPackage (logout screen)"
expect '[[ ! -e "$XDG_CONFIG_HOME/kscreenlockerrc" ]]' "no picture: kscreenlockerrc untouched"
expect '! grep -q -- "--group Desktop\|appletsrc" "$KCONF_LOG"' "panels not touched"
expect 'has "$out" "Undo: plasma/theme.sh --revert"' "says how to undo"
"$REPO/plasma/theme.sh" --revert >/dev/null 2>&1
expect '[[ ! -e "$THEME" && -z "$(cfg ksplashrc KSplash Theme)" && -z "$(cfg kdeglobals KDE LookAndFeelPackage)" ]]' \
    "--revert removes the package and unsets the keys again"
expect '[[ ! -d "$XDG_DATA_HOME/plasma/look-and-feel" || -z "$(ls -A "$XDG_DATA_HOME/plasma/look-and-feel")" ]]' "no empty dirs left"

# Settings that were there before, a picture, a stale installed package.
mkdir -p "$HOME/Pictures" "$THEME/contents"
printf 'png' > "$PIC"
printf 'old' > "$THEME/contents/old.qml"
printf '[KSplash]\nEngine=none\nTheme=None\n' > "$XDG_CONFIG_HOME/ksplashrc"
printf '[General]\nColorScheme=MonoSlate\n\n[KDE]\nLookAndFeelPackage=org.kde.breezedark.desktop\nAutomaticLookAndFeel=true\n' \
    > "$XDG_CONFIG_HOME/kdeglobals"
printf '[Greeter]\nWallpaperPlugin=org.kde.color\n\n[Greeter][Wallpaper][org.kde.image][General]\nImage=file:///old.png\n' \
    > "$XDG_CONFIG_HOME/kscreenlockerrc"
start="$(snapshot "$HOME")"
out="$("$REPO/plasma/theme.sh" --check 2>&1)"
expect 'has "$out" "splash screen  off -> MONO SLATE"' "--check: splash turned off before"
expect 'has "$out" "lock screen    wallpaper plugin org.kde.color -> org.kde.image" && has "$out" "lock screen    file:///old.png -> $PIC"' \
    "--check: lock screen picture"
expect 'has "$out" "switches global themes by time of day"' "--check: warns about day/night switching"
"$REPO/plasma/theme.sh" >/dev/null 2>&1
expect '[[ ! -e "$THEME/contents/old.qml" ]]' "stale package file removed"
expect '[[ $(cfg kscreenlockerrc Greeter Wallpaper org.kde.image General Image) == "file://$PIC" && $(cfg kscreenlockerrc Greeter WallpaperPlugin) == org.kde.image ]]' \
    "lock screen shows ~/Pictures/nothing-dots.png"
expect '[[ $(cfg kdeglobals General ColorScheme) == MonoSlate ]]' "other keys kept"
"$REPO/plasma/theme.sh" >/dev/null 2>&1
expect '[[ $(find "$XDG_STATE_HOME/mono-slate/plasma-backups" -maxdepth 1 -name "theme-2*" | wc -l) -eq 2 ]]' "second run, second backup"
"$REPO/plasma/theme.sh" --revert >/dev/null 2>&1
expect '[[ $(cfg ksplashrc KSplash Theme) == org.monoslate.desktop && -e "$THEME/contents/splash/Splash.qml" ]]' \
    "first --revert steps back to the first run"
out="$("$REPO/plasma/theme.sh" --revert 2>&1)"
expect '[[ "$(snapshot "$HOME")" == "$start" ]]' "second --revert: back to the start, stale file and all"
expect '[[ $(cfg ksplashrc KSplash Engine) == none && $(cfg kscreenlockerrc Greeter Wallpaper org.kde.image General Image) == file:///old.png ]]' \
    "earlier values restored"
out="$("$REPO/plasma/theme.sh" --revert 2>&1)"; rc=$?
expect '[[ $rc -ne 0 ]] && has "$out" "No global theme backup"' "nothing left to revert"
rm -rf "$THEME" "$PIC"

# ── sddm.sh ──────────────────────────────────────────────────────────────
echo "plasma/sddm.sh"
R="$T/root"
DST="$R/usr/share/sddm/themes/mono-slate"
CONF="$R/etc/sddm.conf.d/kde_settings.conf"
mkdir -p "$R/usr/share/sddm/themes" "$T/fonts" "$HOME/Pictures"
for f in display mono mono-bold icons; do printf '%s' "$f-font" > "$T/fonts/$f.ttf"; done
[[ -n $REAL_DOTO ]] && cp "$REAL_DOTO" "$T/fonts/display.ttf"
cat > "$FC_MAP" <<EOF
Doto:weight=bold|Doto,Doto Black|$T/fonts/display.ttf
Space Mono:style=Regular|Space Mono|$T/fonts/mono.ttf
Space Mono:style=Bold|Space Mono|$T/fonts/mono-bold.ttf
Symbols Nerd Font Mono|Symbols Nerd Font Mono|$T/fonts/icons.ttf
EOF
printf 'png' > "$PIC"
sddm() { env DESTDIR="$R" SUDO_USER=tester "$REPO/plasma/sddm.sh" "$@" 2>&1; }

before="$(snapshot "$R")"
out="$(sddm --check)"
expect '[[ "$(snapshot "$R")" == "$before" ]]' "--check changes nothing"
expect 'has "$out" "login theme  SDDM'"'"'s default -> mono-slate"' "--check: from SDDM's default"
expect 'has "$out" "font display: $T/fonts/display.ttf" && has "$out" "font icons: $T/fonts/icons.ttf"' "--check: fonts found"
expect 'has "$out" "background: $PIC"' "--check: background picture"
expect '! grep -q "$HOME/.cache" "$FC_LOG" && grep -q "^$HOME " "$FC_LOG"' "fontconfig runs as the user sees it, cache kept out of their home"

out="$(sddm)"; rc=$?
expect '[[ $rc -eq 0 ]]' "apply succeeds"
expect 'for f in Main.qml Tokens.qml Dot.qml metadata.desktop theme.conf preview.png; do cmp -s "$REPO/plasma/sddm/mono-slate/$f" "$DST/$f" || exit 1; done' \
    "theme files installed"
expect '[[ -f $DST/fonts/mono.ttf && -f $DST/fonts/mono-bold.ttf && -f $DST/fonts/icons.ttf && -f $DST/fonts/display.ttf ]]' "fonts copied"
expect 'cmp -s "$PIC" "$DST/background.png"' "background copied"
expect '[[ "$(cat "$DST/theme.conf.user")" == $'"'"'[General]\nbackground=background.png\nfonts=display mono mono-bold icons'"'"' ]]' \
    "theme.conf.user names the picture and fonts"
expect '[[ $(cfg "$CONF" Theme Current) == mono-slate ]]' "selected in kde_settings.conf"
if [[ -n $REAL_DOTO ]]; then
    expect '"$REAL_PYTHON" -c "import sys; from fontTools.ttLib import TTFont; f = TTFont(sys.argv[1]); sys.exit(\"fvar\" in f or f[\"OS/2\"].usWeightClass != 700)" "$DST/fonts/display.ttf"' \
        "Doto cut to a static Bold instance"
    out="$(env PATH="$T/nofonttools:$PATH" DESTDIR="$R" SUDO_USER=tester "$REPO/plasma/sddm.sh" 2>&1)"
    expect 'cmp -s "$T/fonts/display.ttf" "$DST/fonts/display.ttf"' "without fontTools: the variable Doto as it is"
    env DESTDIR="$R" SUDO_USER=tester "$REPO/plasma/sddm.sh" --revert >/dev/null 2>&1
else
    echo "  skip  Doto instancing (Doto not installed here)"
fi
out="$(sddm --revert)"
expect '[[ ! -e $DST && ! -e $CONF ]]' "--revert removes the theme and the config file it created"
expect 'has "$out" "SDDM'"'"'s default theme"' "--revert says the default is back"

# Existing config and an older installed theme; files that win over ours.
mkdir -p "$DST" "$R/etc/sddm.conf.d"
printf 'old' > "$DST/Main.qml"
printf '[Autologin]\nUser=\n\n[Theme]\nCurrent=breeze\nCursorTheme=breeze_cursors\n' > "$CONF"
printf '[Theme]\nCurrent=elarun\n' > "$R/etc/sddm.conf.d/10-early.conf"
printf '[Theme]\nCurrent=maldives\n' > "$R/etc/sddm.conf.d/zz-late.conf"
printf '[General]\nNumlock=on\n\n[Theme]\n  Current = maya\n' > "$R/etc/sddm.conf"
start="$(snapshot "$R")"
out="$(sddm --check)"
expect 'has "$out" "login theme  breeze -> mono-slate"' "--check: from breeze"
expect 'has "$out" "/etc/sddm.conf.d/zz-late.conf: Current=maldives" && has "$out" "/etc/sddm.conf: Current=maya" && ! has "$out" "10-early"' \
    "--check: names the files that win, not the ones that don't"
out="$(sddm)"
expect 'has "$out" "warning: these files set another theme"' "apply warns about them too"
expect '[[ $(cfg "$CONF" Theme Current) == mono-slate && $(cfg "$CONF" Theme CursorTheme) == breeze_cursors && $(cfg "$CONF" Autologin User) == "" ]] && grep -q "^\[Autologin\]" "$CONF"' \
    "only [Theme] Current changes"
rm "$R/etc/sddm.conf.d/zz-late.conf" "$R/etc/sddm.conf"
start="$(cd "$R" && printf '%s\n' "$start" | grep -v "zz-late.conf\|etc/sddm.conf$")"
sddm --revert >/dev/null
expect '[[ "$(snapshot "$R")" == "$start" ]]' "--revert: older theme and breeze back"
expect '[[ $(cfg "$CONF" Theme Current) == breeze ]]' "Current=breeze again"

# A missing font, no picture, not run through sudo.
rm -f "$PIC"
grep -v '^Doto' "$FC_MAP" > "$FC_MAP.new" && mv "$FC_MAP.new" "$FC_MAP"
out="$(sddm)"
expect '[[ ! -e $DST/fonts/display.ttf && ! -e $DST/background.png ]] && grep -qx "fonts=mono mono-bold icons" "$DST/theme.conf.user" && ! grep -q background "$DST/theme.conf.user"' \
    "missing font and picture: left out"
sddm --revert >/dev/null
out="$(env DESTDIR="$R" "$REPO/plasma/sddm.sh" 2>&1)"
expect 'has "$out" "warning: not run through sudo or doas"' "plain root: warns, no picture"
env DESTDIR="$R" "$REPO/plasma/sddm.sh" --revert >/dev/null 2>&1
printf 'png' > "$PIC"
out="$(env DESTDIR="$R" DOAS_USER=tester "$REPO/plasma/sddm.sh" 2>&1)"
expect 'cmp -s "$PIC" "$DST/background.png"' "doas works like sudo"
env DESTDIR="$R" "$REPO/plasma/sddm.sh" --revert >/dev/null 2>&1
out="$(env DESTDIR="$R" "$REPO/plasma/sddm.sh" --revert 2>&1)"; rc=$?
expect '[[ $rc -ne 0 ]] && has "$out" "No SDDM theme backup"' "nothing left to revert"

exit $fail
