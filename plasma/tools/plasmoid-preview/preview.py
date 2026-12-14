#!/usr/bin/env python3
"""Load each MONO SLATE plasmoid against mocked Plasma modules, check its
behaviour, and render the top bar to docs/preview-topbar.png.

Needs PySide6 (pip install PySide6-Essentials); runs offscreen. Any QML
warning (type error, binding loop, missing property) fails the run.

  preview.py            test, then write the preview
  preview.py --no-png   test only
"""
import os
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
os.environ.setdefault("QT_SCALE_FACTOR", "2")

from PySide6.QtCore import (Q_ARG, QDateTime, QMetaObject, QPoint, QPointF, QRectF, Qt,  # noqa: E402
                            QUrl, qInstallMessageHandler)
from PySide6.QtGui import QColor, QGuiApplication, QImage, QPainter, QWheelEvent  # noqa: E402
from PySide6.QtQml import QJSValue, QQmlComponent, QQmlEngine  # noqa: E402
from PySide6.QtQuick import QQuickWindow  # noqa: E402
from PySide6.QtSvg import QSvgRenderer  # noqa: E402
from PySide6.QtTest import QTest  # noqa: E402

import mocks  # noqa: E402

REPO = Path(__file__).resolve().parents[3]
PKGS = REPO / "plasma/plasmoids"
ICON = REPO / "plasma/icons/mono-slate-launcher.svg"
OUT = REPO / "docs/preview-topbar.png"

APPLET_H = 22      # applet height in a 32 px panel (Panel.qml paddings of 5)
PANEL_H = 32
PANEL_W = 1280

WARNINGS = []
FAILURES = []


def on_message(mode, context, message):
    if "qt.svg" in message or "propagateSizeHints" in message:
        return
    WARNINGS.append(message)


def prop(obj, name):
    """A QML property as a plain Python value (QJSValue → dict/list)."""
    v = obj.property(name)
    return v.toVariant() if isinstance(v, QJSValue) else v


def check(cond, what):
    print(("  ok    " if cond else "  FAIL  ") + what)
    if not cond:
        FAILURES.append(what)


def defaults(pid: str) -> dict:
    """Config defaults from the package's main.xml (also validates it)."""
    ns = {"k": "http://www.kde.org/standards/kcfg/1.0"}
    root = ET.parse(PKGS / pid / "contents/config/main.xml").getroot()
    out = {}
    for e in root.iterfind(".//k:entry", ns):
        kind = e.get("type").lower()
        d = e.find("k:default", ns)
        text = d.text if d is not None and d.text else ""
        out[e.get("name")] = (int(text) if kind in ("int", "uint") else text == "true" if kind == "bool"
                              else [s for s in text.split(",") if s] if kind == "stringlist" else text)
    return out


def config_keys_used(pid: str) -> set:
    keys = set()
    for f in (PKGS / pid / "contents/ui").glob("config*.qml"):
        keys |= {k for k in re.findall(r"property \w+(?:<\w+>)? cfg_(\w+)", f.read_text())
                 if not k.endswith("Default")}
    return keys


class Harness:
    def __init__(self, pid, config=None, width=600):
        self.pid = pid
        cfg = defaults(pid)
        cfg.update(config or {})
        self.applet = mocks.Applet(pid, cfg)
        mocks.CURRENT_APPLET = self.applet
        mocks.INSTANCES.clear()
        mocks.SESSION_BUS.calls.clear()
        self.engine = QQmlEngine()
        self.engine.rootContext().setContextObject(mocks.LOCALIZED)
        self.engine.rootContext().setContextProperty("mockSensors", SENSORS)
        self.engine.rootContext().setContextProperty("mockNow", NOW)
        self.window = QQuickWindow()
        self.window.setColor(QColor(0, 0, 0, 0))
        self.window.resize(width, APPLET_H)
        main_qml = QUrl.fromLocalFile(str(PKGS / pid / "contents/ui/main.qml"))
        self.comp = comp = QQmlComponent(self.engine, main_qml)
        self.root = comp.create()
        if comp.isError() or self.root is None:
            for e in comp.errors():
                print("  QML error:", e.toString())
            sys.exit(f"{pid}: failed to load")
        QQmlEngine.setObjectOwnership(self.root, QQmlEngine.ObjectOwnership.CppOwnership)
        self.root.setParentItem(self.window.contentItem())
        self.root.setHeight(APPLET_H)
        self.window.show()
        self.settle()

    def model(self, cls):
        return next(o for o in mocks.INSTANCES if isinstance(o, cls))

    def settle(self, ms=450):
        self.root.setWidth(self.root.property("repWidth"))
        QTest.qWait(ms)
        self.root.setWidth(self.root.property("repWidth"))

    def rep(self):
        return self.root.property("rep")

    def width(self):
        return self.root.property("repWidth")

    def click(self, x, y=APPLET_H / 2):
        QTest.mouseClick(self.window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier,
                         QPoint(int(x), int(y)))
        QTest.qWait(20)

    def wheel(self, x, dy):
        pos = QPointF(x, APPLET_H / 2)
        ev = QWheelEvent(pos, self.window.mapToGlobal(pos), QPoint(0, 0), QPoint(0, dy),
                         Qt.MouseButton.NoButton, Qt.KeyboardModifier.NoModifier,
                         Qt.ScrollPhase.NoScrollPhase, False)
        QGuiApplication.sendEvent(self.window, ev)
        QTest.qWait(20)

    def grab(self) -> QImage:
        self.window.resize(int(self.width()), APPLET_H)
        # Resting state: no hover (the pointer from earlier tests may still
        # be over the window), then let colours settle.
        areas = []
        self.each_item(lambda i: areas.append(i) if i.metaObject().className().startswith("QQuickMouseArea")
                       and i.property("hoverEnabled") else None)
        for a in areas:
            a.setProperty("hoverEnabled", False)
        self.settle(400)
        img = self.window.grabWindow()
        img.setDevicePixelRatio(self.window.devicePixelRatio())
        for a in areas:
            a.setProperty("hoverEnabled", True)
        return img

    def each_item(self, fn):
        def walk(item):
            for c in item.childItems():
                fn(c)
                walk(c)
        walk(self.window.contentItem())

    def find_text(self, text):
        hits = []

        def walk(item):
            for c in item.childItems():
                if c.property("text") == text and c.isVisible():
                    hits.append(c)
                walk(c)
        walk(self.window.contentItem())
        return hits

    def calls(self):
        return [(c["member"], c.get("arguments", [])) for c in mocks.SESSION_BUS.calls]

    def close(self):
        self.window.close()
        self.root.deleteLater()
        self.window.deleteLater()
        QTest.qWait(10)


NOW = QDateTime.fromString("2026-12-14T16:25:00", Qt.DateFormat.ISODate)
SENSORS = {"cpu/all/usage": 23.4, "memory/physical/usedPercent": 61.0, "gpu/all/usage": 94.2}

DESKTOPS = {"ids": ["d1", "d2", "d3", "d4"], "names": ["Desktop 1", "Desktop 2", "Desktop 3", "Desktop 4"],
            "current": "d2"}
TASKS = [
    {"display": "Files — Dolphin", "AppId": "org.kde.dolphin", "IsWindow": True, "VirtualDesktops": ["d1"],
     "WinIdList": ["w1"]},
    {"display": "~ : nvim — Konsole", "AppId": "org.kde.konsole", "IsWindow": True, "IsActive": True,
     "VirtualDesktops": ["d2"], "WinIdList": ["w2"]},
    {"display": "Chat", "AppId": "chat", "IsWindow": True, "IsDemandingAttention": True,
     "VirtualDesktops": ["d4"], "WinIdList": ["w3"]},
    {"display": "Sticky note", "AppId": "notes", "IsWindow": True, "IsOnAllVirtualDesktops": True,
     "VirtualDesktops": [], "WinIdList": ["w4"]},
    {"display": "Starting…", "AppId": "startup", "IsWindow": False, "IsStartup": True,
     "VirtualDesktops": ["d3"]},
    {"display": "Pager-hidden", "AppId": "hidden", "IsWindow": True, "SkipPager": True,
     "VirtualDesktops": ["d3"], "WinIdList": ["w5"]},
]


def test_dots():
    print("org.monoslate.dots")
    mocks.VirtualDesktopInfo.STATE = dict(DESKTOPS)
    mocks.TasksModel.ROWS = TASKS
    h = Harness("org.monoslate.dots")
    img = h.grab()
    occ = prop(h.root, "occupied")
    urg = prop(h.root, "urgent")
    check(sorted(occ.keys()) == ["d1", "d2", "d4"], f"occupied desktops d1 d2 d4 (got {sorted(occ.keys())})")
    check(sorted(urg.keys()) == ["d4"], "d4 asks for attention")
    check(h.root.property("slots") == 10, "10 dots by default")
    # 9 × (6 + 8) + (18 + 8) for the current one, 2 px apart, 8 px padding each side.
    check(h.width() == 9 * 14 + 26 + 9 * 2 + 16, f"strip width 186 (got {h.width()})")
    check(h.root.property("toolTipMainText") == "Desktop 2", "tooltip names the current desktop")

    x0 = 8  # padding
    centres = []
    x = x0
    for i in range(10):
        w = 26 if i == 1 else 14
        centres.append(x + w / 2)
        x += w + 2

    h.click(centres[1])
    check(h.calls() == [], "clicking the current desktop does nothing")
    h.click(centres[0])
    check(h.calls() == [("setCurrentDesktop", [1])], "click desktop 1 → setCurrentDesktop(1)")
    mocks.SESSION_BUS.calls.clear()
    h.click(centres[5])
    check(h.calls() == [("createDesktop", [4, ""]), ("createDesktop", [5, ""]), ("setCurrentDesktop", [6])],
          f"click dot 6 of 4 → add desktops 5 and 6, switch (got {h.calls()})")
    sig = [c.get("signature") for c in mocks.SESSION_BUS.calls]
    check(sig == ["(us)", "(us)", "(i)"], "D-Bus signatures (us), (i)")
    check(all(c["service"] == "org.kde.KWin" for c in mocks.SESSION_BUS.calls), "calls go to org.kde.KWin")
    mocks.SESSION_BUS.calls.clear()
    h.wheel(centres[3], -120)
    h.wheel(centres[3], 120)
    check(h.calls() == [("nextDesktop", []), ("previousDesktop", [])], "scroll down → next, up → previous")
    mocks.SESSION_BUS.calls.clear()
    h.wheel(centres[3], -60)
    check(h.calls() == [], "half a notch does nothing")
    h.wheel(centres[3], -60)
    check(h.calls() == [("nextDesktop", [])], "two half notches → one step")

    actions = h.applet._actions
    check([a.property("text") for a in actions] == ["Add Virtual Desktop", "Remove Last Virtual Desktop",
                                                     "Configure Virtual Desktops…"], "context menu actions")
    mocks.SESSION_BUS.calls.clear()
    actions[1].trigger()
    actions[0].trigger()
    check(h.calls() == [("removeDesktop", ["d4"]), ("createDesktop", [4, ""])], "remove last / add desktop")

    tasks = h.model(mocks.TasksModel)
    tasks.update(2, IsDemandingAttention=False)
    QTest.qWait(120)
    check(sorted(prop(h.root, "urgent").keys()) == [], "attention cleared on dataChanged")
    tasks.set_rows([])
    QTest.qWait(120)
    check(sorted(prop(h.root, "occupied").keys()) == [], "no windows → all hollow")
    tasks.set_rows(TASKS)
    QTest.qWait(120)
    h.close()
    return img


def test_windowtitle():
    print("org.monoslate.windowtitle")
    mocks.TasksModel.ROWS = TASKS
    h = Harness("org.monoslate.windowtitle")
    img = h.grab()
    check(h.root.property("appClass") == "konsole", "class is the last part of org.kde.konsole")
    check(h.root.property("title") == "~ : nvim — Konsole", "title of the active window")
    check(len(h.find_text("KONSOLE")) == 1, "class shown upper-case")
    w = h.width()
    check(0 < w < 420, f"short title fits ({w:.0f} px)")
    tasks = h.model(mocks.TasksModel)
    tasks.update(1, display="x" * 400)
    h.settle()
    check(h.width() == 420, f"long title capped at maxWidth 420 (got {h.width()})")
    tasks.update(1, IsActive=False)
    tasks.update(0, IsActive=True)
    QTest.qWait(30)
    check(h.rep().property("opacity") < 1, "fades in on a window switch")
    h.settle()
    check(h.rep().property("opacity") == 1, "fade completes")
    check(h.root.property("appClass") == "dolphin", "follows the active window")
    tasks.update(0, display="Files — Dolphin (2)")
    QTest.qWait(30)
    check(h.rep().property("opacity") == 1, "no fade when only the title changes")
    tasks.update(0, IsActive=False)
    h.settle()
    check(h.width() == 0, "nothing active → zero width")
    tasks.update(1, IsActive=True, display="~ : nvim — Konsole")
    h.settle()
    h.close()

    h = Harness("org.monoslate.windowtitle", {"showClass": False, "maxWidth": 200})
    check(not h.find_text("KONSOLE"), "class can be hidden")
    check(h.width() <= 200, "maxWidth setting honoured")
    h.close()
    return img


def test_clock():
    print("org.monoslate.clock")
    h = Harness("org.monoslate.clock")
    img = h.grab()
    check(len(h.find_text("16:25")) == 1, "time HH:mm")
    check(len(h.find_text("MON 14 DEC")) == 1, "date ddd dd MMM, upper-case")
    time_item = h.find_text("16:25")[0]
    font = time_item.property("font")
    check(font.family() == "Doto" and font.bold(), "time in Doto bold")
    w = h.width()
    h.click(w / 2)
    check(h.root.property("expanded") is True, "click opens the calendar")
    h.click(w / 2)
    check(h.root.property("expanded") is False, "second click closes it")
    h.rep().forceActiveFocus()
    QTest.keyClick(h.window, Qt.Key.Key_Space)
    check(h.root.property("expanded") is True, "Space opens it from the keyboard")
    h.root.setProperty("expanded", False)
    QMetaObject.invokeMethod(h.root, "createFull", Q_ARG("QVariant", h.window.contentItem()))
    full = h.root.property("fullRepresentationItem")
    check(full is not None, "calendar popup builds")
    month = next((c for c in full.childItems() if c.property("resets") is not None), None)
    plugins = month.property("eventPluginsManager").property("enabledPlugins") if month else None
    check(plugins == ["holidaysevents"], "holidays add-on enabled by default")
    h.root.setProperty("expanded", True)
    QTest.qWait(10)
    check(month.property("resets") >= 1, "calendar resets to today when opened")
    check(h.root.property("hideOnWindowDeactivate") is True, "popup closes on focus loss unless pinned")
    h.close()

    h = Harness("org.monoslate.clock", {"showDate": False, "timeFormat": "h:mm AP"})
    check(len(h.find_text("4:25 PM")) == 1, "custom time format")
    check(not h.find_text("MON 14 DEC") and h.width() < w * 0.7, "date can be hidden")
    h.close()
    return img


def test_stats():
    print("org.monoslate.stats")
    h = Harness("org.monoslate.stats")
    img = h.grab()
    for label, value in (("CPU", "23"), ("RAM", "61"), ("GPU", "94")):
        check(len(h.find_text(label)) == 1 and len(h.find_text(value)) == 1, f"{label} {value}")
    gpu_val = h.find_text("94")[0]
    check(gpu_val.property("color").name() == "#d71921", "94 % turns accent")
    check(h.find_text("23")[0].property("color").name() == "#eeeeee", "23 % stays light")
    full = h.width()
    h.close()

    SENSORS.pop("gpu/all/usage")
    h = Harness("org.monoslate.stats")
    check(not h.find_text("GPU"), "no GPU sensor → GPU hidden")
    check(h.width() < full, "and the strip shrinks")
    h.close()
    h = Harness("org.monoslate.stats", {"showRam": False})
    check(not h.find_text("RAM"), "RAM can be hidden")
    h.close()
    SENSORS["gpu/all/usage"] = 94.2
    return img


def test_config_pages():
    print("config pages")
    for pid in sorted(p.name for p in PKGS.iterdir()):
        keys = set(defaults(pid))
        used = config_keys_used(pid)
        internal = {"pin", "enabledCalendarPlugins"}
        check(used <= keys, f"{pid}: every cfg_ key is in main.xml")
        missing = sorted(keys - internal - used)
        check(not missing, f"{pid}: every main.xml key has a control {missing}")
        for f in sorted((PKGS / pid / "contents").rglob("*.qml")):
            text = f.read_text()
            check(text.count("{") == text.count("}"), f"{f.relative_to(PKGS)} braces balance")


def panel(images):
    """Compose the bar: launcher, dots, title | clock | stats, tray."""
    dpr = 2
    img = QImage(PANEL_W * dpr, PANEL_H * dpr, QImage.Format.Format_ARGB32_Premultiplied)
    img.setDevicePixelRatio(dpr)
    p = QPainter(img)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.fillRect(QRectF(0, 0, PANEL_W, PANEL_H), QColor("#08090a"))
    bar = QColor("#101010")
    bar.setAlphaF(0.88)
    p.fillRect(QRectF(0, 0, PANEL_W, PANEL_H), bar)
    p.fillRect(QRectF(0, PANEL_H - 1, PANEL_W, 1), QColor("#333333"))
    top = (PANEL_H - APPLET_H) / 2 - 0.5

    x = 5
    QSvgRenderer(str(ICON)).render(p, QRectF(x, top, 22, 22))
    x += 22 + 4
    for key in ("dots", "title"):
        p.drawImage(QPointF(x, top), images[key])
        x += images[key].width() / dpr + 4
    clock = images["clock"]
    p.drawImage(QPointF(round((PANEL_W - clock.width() / dpr) / 2), top), clock)

    # Stock system tray, sketched: four 16 px icons, 4 px apart.
    tray_w = 4 * 16 + 3 * 6
    tx = PANEL_W - 5 - tray_w
    p.setPen(Qt.PenStyle.NoPen)
    p.setBrush(QColor("#a0a0a0"))
    for i in range(4):
        cx = tx + i * 22 + 8
        p.drawEllipse(QPointF(cx, PANEL_H / 2 - 0.5), 2.5, 2.5)
    stats = images["stats"]
    p.drawImage(QPointF(tx - 6 - stats.width() / dpr, top), stats)
    p.end()
    return img


def main():
    qInstallMessageHandler(on_message)
    app = QGuiApplication(sys.argv)  # noqa: F841
    mocks.register()
    images = {
        "dots": test_dots(),
        "title": test_windowtitle(),
        "clock": test_clock(),
        "stats": test_stats(),
    }
    test_config_pages()
    if WARNINGS:
        print("QML warnings:")
        for w in WARNINGS:
            print("  ", w)
        FAILURES.append("QML warnings")
    if FAILURES:
        sys.exit(f"{len(FAILURES)} failed")
    print("all passed")
    if "--no-png" not in sys.argv:
        panel(images).save(str(OUT))
        print(f"wrote {OUT.relative_to(REPO)}")


if __name__ == "__main__":
    main()
