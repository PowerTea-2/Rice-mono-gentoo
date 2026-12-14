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
OUT_CALENDAR = REPO / "docs/preview-calendar.png"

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
        mocks.CALENDARS.clear()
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

    def each_item(self, fn, window=None):
        def walk(item):
            for c in item.childItems():
                fn(c)
                walk(c)
        walk((window or self.window).contentItem())

    def find_text(self, text, window=None):
        hits = []
        self.each_item(lambda c: hits.append(c) if c.property("text") == text and c.isVisible() else None,
                       window)
        return hits

    def popup(self):
        """Build the full representation in its own window, sized to it."""
        self.pwin = QQuickWindow()
        self.pwin.setColor(QColor("#171717"))
        self.pwin.resize(400, 400)
        QMetaObject.invokeMethod(self.root, "createFull", Q_ARG("QVariant", self.pwin.contentItem()))
        full = self.root.property("fullRepresentationItem")
        if full is None:
            return None
        full.setWidth(full.implicitWidth())
        full.setHeight(full.implicitHeight())
        self.pwin.resize(int(full.implicitWidth()), int(full.implicitHeight()))
        self.pwin.show()
        QTest.qWait(50)
        return full

    def grab_popup(self) -> QImage:
        areas = []
        self.each_item(lambda i: areas.append(i) if i.metaObject().className().startswith("QQuickMouseArea")
                       and i.property("hoverEnabled") else None, self.pwin)
        for a in areas:
            a.setProperty("hoverEnabled", False)
        QTest.qWait(400)
        img = self.pwin.grabWindow()
        img.setDevicePixelRatio(self.pwin.devicePixelRatio())
        for a in areas:
            a.setProperty("hoverEnabled", True)
        return img

    def pclick(self, item):
        pos = item.mapToScene(QPointF(item.width() / 2, item.height() / 2)).toPoint()
        QTest.mouseClick(self.pwin, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, pos)
        QTest.qWait(30)

    def pwheel(self, item, dy):
        pos = item.mapToScene(QPointF(item.width() / 2, item.height() / 2))
        ev = QWheelEvent(pos, self.pwin.mapToGlobal(pos), QPoint(0, 0), QPoint(0, dy),
                         Qt.MouseButton.NoButton, Qt.KeyboardModifier.NoModifier,
                         Qt.ScrollPhase.NoScrollPhase, False)
        QGuiApplication.sendEvent(self.pwin, ev)
        QTest.qWait(30)

    def texts(self, window=None):
        out = []
        self.each_item(lambda i: out.append(i) if i.metaObject().className().startswith("QQuickText")
                       and i.isVisible() and i.property("text") else None, window)
        return out

    def calls(self):
        return [(c["member"], c.get("arguments", [])) for c in mocks.SESSION_BUS.calls]

    def close(self):
        if getattr(self, "pwin", None):
            self.pwin.close()
            self.pwin.deleteLater()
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
    check(h.root.property("appClass") == "dolphin" and h.width() > 0,
          "popup or desktop focused → last window stays shown")
    tasks.update(2, display="Chat (1)")
    h.settle()
    check(h.root.property("title") == "Files — Dolphin (2)", "held window survives other rows changing")
    QTest.qWait(30)
    check(h.rep().property("opacity") == 1, "no fade when focus returns to the held window")
    tasks.remove(0)
    h.settle()
    check(h.width() == 0, "held window closed, minimised or on another desktop → zero width")
    tasks.update(0, IsActive=True, display="~ : nvim — Konsole")
    h.settle()
    check(h.root.property("appClass") == "konsole", "next active window shows again")
    check(tasks.property("filterMinimized") is True and tasks.property("filterByVirtualDesktop") is True
          and tasks.property("virtualDesktop") == "d2", "only this desktop's open windows")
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
    check(h.root.property("hideOnWindowDeactivate") is True, "popup closes on focus loss")
    h.root.setProperty("expanded", False)
    h.close()

    popup_img = test_calendar()

    h = Harness("org.monoslate.clock", {"showDate": False, "timeFormat": "h:mm AP"})
    check(len(h.find_text("4:25 PM")) == 1, "custom time format")
    check(not h.find_text("MON 14 DEC") and h.width() < w * 0.7, "date can be hidden")
    h.close()
    return img, popup_img


def dt(text):
    return QDateTime.fromString(text, Qt.DateFormat.ISODate)


def ev(title, kind="Events", minor=False, start=None):
    return {"title": title, "eventType": kind, "isMinor": minor, "isAllDay": start is None,
            "startDateTime": dt(start or "2026-12-14T00:00:00"), "description": "", "eventColor": ""}


EVENTS = {
    "2026-12-05": [ev("Međunarodni dan volontera", mocks.HOLIDAYS)],
    "2026-12-06": [ev("Sveti Nikola", mocks.HOLIDAYS)],
    "2026-12-14": [ev("Dentist", start="2026-12-14T09:30:00"), ev("Backup", "Todo", minor=True)],
    "2026-12-25": [ev("Božić", mocks.HOLIDAYS)],
    "2026-12-26": [ev("Sveti Stjepan", mocks.HOLIDAYS)],
    "2027-01-01": [ev("Nova godina", mocks.HOLIDAYS)],
}


def cell_dots(h, day):
    """Colours of the event dots under the grid cell showing `day`."""
    label = next(t for t in h.find_text(day, h.pwin) if t.property("font").pixelSize() == 11)
    cell = label.parentItem()
    row = next(c for c in cell.childItems() if c.metaObject().className().startswith("QQuickRow"))
    return [d.property("color").name() for d in row.childItems()
            if d.metaObject().className().startswith("QQuickRectangle")]


def test_calendar():
    print("org.monoslate.clock calendar")
    mocks.EVENTS.clear()
    mocks.EVENTS.update(EVENTS)
    h = Harness("org.monoslate.clock", {"firstDayOfWeek": 1})
    full = h.popup()
    cal = mocks.CALENDARS[-1]
    check(full is not None and cal._model.manager is not None, "popup builds, add-ons wired to the model")
    plugins = cal._model.manager.property("enabledPlugins")
    check(plugins == ["holidaysevents"], "holidays add-on on by default")
    check(cal.property("year") == 2026 and cal.property("month") == 12, "backend on this month")
    img = h.grab_popup()

    check(len(h.find_text("DECEMBER 2026", h.pwin)) == 1, "caption MONTH YEAR")
    heads = [t.property("text") for t in h.texts(h.pwin) if t.property("font").pixelSize() == 9
             and len(t.property("text")) == 1]
    check(heads[:7] == ["M", "T", "W", "T", "F", "S", "S"], f"weekdays from Monday ({''.join(heads[:7])})")
    today = h.find_text("14", h.pwin)[0]
    check(today.property("color").name() == "#101010" and today.property("font").bold(),
          "today: dark bold numeral")
    square = next(c for c in today.parentItem().childItems() if c.property("radius") == 4)
    check(square.property("color").name() == "#eeeeee", "on a light square")
    days = [t for t in h.texts(h.pwin)
            if t.property("font").pixelSize() == 11 and t.property("text").isdigit()]
    check(days[0].property("text") == "30" and days[0].property("color").name() == "#4a4a4a"
          and days[-1].property("text") == "3" and len(days) == 35,
          "5 weeks, Mon 30 Nov to Sun 3 Jan, other months muted")
    check(cell_dots(h, "25") == ["#d71921"], "holiday: accent dot")
    check(cell_dots(h, "14") == ["#eeeeee", "#707070"], "event white, minor grey")
    check(cell_dots(h, "13") == [], "no events, no dots")
    agenda = [t.property("text") for t in h.texts(h.pwin) if t.property("text") in ("Dentist", "Backup")]
    check(agenda == ["Backup", "Dentist"], f"today's agenda, minor first ({agenda})")
    check(len(h.find_text("09:30", h.pwin)) == 1 and len(h.find_text("TODAY  ·  MON 14 DEC", h.pwin)) == 1,
          "agenda header and times")

    h.pclick(h.find_text("25", h.pwin)[0])
    check(len(h.find_text("FRI 25 DEC", h.pwin)) == 1 and len(h.find_text("Božić", h.pwin)) == 1
          and len(h.find_text("HOLIDAY", h.pwin)) == 1 and len(h.find_text("ALL DAY", h.pwin)) == 1,
          "click a day → its agenda")
    h.pclick(h.find_text("2", h.pwin)[0])
    check(len(h.find_text("Nothing scheduled", h.pwin)) == 1
          and len(h.find_text("Sat 5 Dec  ·  Međunarodni dan volontera", h.pwin)) == 1,
          "empty day → next item on screen")

    h.pclick(h.find_text("1", h.pwin)[-1])
    check(len(h.find_text("JANUARY 2027  ↺", h.pwin)) == 1 and (2027, 1) in cal.moves,
          "next month's day → that month, backend follows")
    check(len(h.find_text("Nova godina", h.pwin)) == 1, "with its agenda")
    h.pclick(h.find_text("JANUARY 2027  ↺", h.pwin)[0])
    check(len(h.find_text("DECEMBER 2026", h.pwin)) == 1 and full.property("selectedKey") == "",
          "caption click → back to today")

    h.pclick(h.find_text("→", h.pwin)[0])
    check(full.property("offset") == 1, "→ next month")
    h.pclick(h.find_text("←", h.pwin)[0])
    h.pclick(h.find_text("←", h.pwin)[0])
    check(full.property("offset") == -1 and len(h.find_text("NOVEMBER 2026  ↺", h.pwin)) == 1, "← previous")
    full.forceActiveFocus()
    QTest.keyClick(h.pwin, Qt.Key.Key_Right)
    QTest.keyClick(h.pwin, Qt.Key.Key_Right)
    check(full.property("offset") == 1, "→ key")
    QTest.keyClick(h.pwin, Qt.Key.Key_Home)
    check(full.property("offset") == 0, "Home → today")
    h.pwheel(h.find_text("14", h.pwin)[0], -120)
    check(full.property("offset") == 1, "wheel down → next month")
    h.root.setProperty("expanded", True)
    QTest.qWait(10)
    check(full.property("offset") == 0, "opens on today")

    standup = ev("Standup", start="2026-12-14T08:00:00")
    cal._model.deliver({**EVENTS, "2026-12-14": EVENTS["2026-12-14"] + [standup],
                        "2026-12-10": [ev("Gym", start="2026-12-10T18:00:00")]})
    QTest.qWait(20)
    check(cell_dots(h, "10") == ["#eeeeee"], "events arriving later show up")
    agenda = [t.property("text") for t in h.texts(h.pwin)
              if t.property("text") in ("Dentist", "Backup", "Standup")]
    check(agenda == ["Backup", "Standup", "Dentist"], f"today's agenda refreshes, by time ({agenda})")
    h.close()

    h = Harness("org.monoslate.clock", {"showWeekNumbers": True, "firstDayOfWeek": 1})
    h.popup()
    weeks = [t.property("text") for t in h.texts(h.pwin) if t.property("color").name() == "#4a4a4a"
             and t.property("font").pixelSize() == 9]
    check(weeks == ["49", "50", "51", "52", "53"], f"ISO week numbers ({weeks})")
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
        internal = {"enabledCalendarPlugins"}
        check(used <= keys, f"{pid}: every cfg_ key is in main.xml")
        missing = sorted(keys - internal - used)
        check(not missing, f"{pid}: every main.xml key has a control {missing}")
        for f in sorted((PKGS / pid / "contents").rglob("*.qml")):
            text = f.read_text()
            check(text.count("{") == text.count("}"), f"{f.relative_to(PKGS)} braces balance")


def popup_frame(content: QImage) -> QImage:
    """The calendar inside a popup frame like the Plasma Style's: surface,
    hairline border, 6 px corners, on the desktop background."""
    dpr = 2
    pad = 24
    w = content.width() / dpr + 2 * pad
    hgt = content.height() / dpr + 2 * pad
    img = QImage(int(w * dpr), int(hgt * dpr), QImage.Format.Format_ARGB32_Premultiplied)
    img.setDevicePixelRatio(dpr)
    img.fill(QColor("#101010"))
    p = QPainter(img)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    frame = QRectF(pad - 6.5, pad - 6.5, content.width() / dpr + 13, content.height() / dpr + 13)
    p.setPen(QColor("#333333"))
    p.setBrush(QColor("#171717"))
    p.drawRoundedRect(frame, 6, 6)
    p.drawImage(QPointF(pad, pad), content)
    p.end()
    return img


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
        "clock": None,
        "stats": test_stats(),
    }
    images["clock"], calendar = test_clock()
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
        popup_frame(calendar).save(str(OUT_CALENDAR))
        print(f"wrote {OUT_CALENDAR.relative_to(REPO)}")


if __name__ == "__main__":
    main()
