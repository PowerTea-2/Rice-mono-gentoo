#!/usr/bin/env python3
"""Load the MONO SLATE global theme's splash and logout screens and the SDDM
login theme against mocked KDE and SDDM objects, check their behaviour, and
render them at 1920x1080:

  docs/preview-{splash,logout,sddm}.png
  plasma/look-and-feel/org.monoslate.desktop/contents/previews/
      preview.png, splash.png        (System Settings thumbnails)
      fullscreenpreview.jpg
  plasma/sddm/mono-slate/preview.png  (SDDM settings thumbnail)

Needs PySide6; runs offscreen. Any QML warning fails the run.

  preview.py            test, then write the previews
  preview.py --no-png   test only
"""
import functools
import os
import shutil
import sys
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
os.environ["QT_SCALE_FACTOR"] = "1"

from PySide6.QtCore import QDateTime, QDate, QObject, QPoint, QPointF, QRect, QRectF, QTime, Qt, QUrl  # noqa: E402
from PySide6.QtCore import qInstallMessageHandler  # noqa: E402
from PySide6.QtGui import QColor, QGuiApplication, QImage, QPainter  # noqa: E402
from PySide6.QtQml import QJSValue, QQmlComponent, QQmlEngine, QQmlProperty  # noqa: E402
from PySide6.QtQuick import QQuickView, QQuickWindow  # noqa: E402
from PySide6.QtTest import QTest  # noqa: E402

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "plasmoid-preview"))
import kdemocks  # noqa: E402
import mocks  # noqa: E402  (Kirigami)

REPO = Path(__file__).resolve().parents[3]
LNF = REPO / "plasma/look-and-feel/org.monoslate.desktop"
SDDM = REPO / "plasma/sddm/mono-slate"
DOCS = REPO / "docs"
W, H = 1920, 1080
# Renders show a fixed time, so the images only change with the design.
FIXED = QDateTime(QDate(2026, 5, 14), QTime(9, 41))

WARNINGS = []
FAILURES = []

ACCENT = "#d71921"
TEXT = "#eeeeee"
BORDER = "#333333"
WARN = "#e2b866"


def on_message(mode, context, message):
    if "qt.svg" in message or "propagateSizeHints" in message:
        return
    WARNINGS.append(message)


def check(cond, what):
    print(("  ok    " if cond else "  FAIL  ") + what)
    if not cond:
        FAILURES.append(what)


def js(v):
    return v.toVariant() if isinstance(v, QJSValue) else v


def hexcolor(v):
    return QColor(v).name()


def walk(item, out=None):
    out = [] if out is None else out
    for c in item.childItems():
        out.append(c)
        walk(c, out)
    return out


def shown(item):
    while item is not None:
        if not item.isVisible() or item.opacity() == 0:
            return False
        item = item.parentItem()
    return True


class Scene:
    """Common helpers over a window's items."""
    window: QQuickWindow

    def items(self, kind=None):
        found = walk(self.window.contentItem())
        return [i for i in found if kind is None or i.inherits(kind)]

    def texts(self):
        return [t.property("text") for t in self.items("QQuickText") if shown(t)]

    def text_item(self, text):
        return next((t for t in self.items("QQuickText") if t.property("text") == text and shown(t)), None)

    def point(self, item, dx=None, dy=None):
        return item.mapToScene(QPointF(item.width() / 2 if dx is None else dx,
                                       item.height() / 2 if dy is None else dy)).toPoint()

    def key(self, key, mod=Qt.KeyboardModifier.NoModifier):
        if isinstance(key, str):
            QTest.keyClick(self.window, key, mod)
        else:
            QTest.keyClick(self.window, key, mod)
        QTest.qWait(30)

    def click(self, where):
        p = where if isinstance(where, QPoint) else self.point(where)
        QTest.mouseClick(self.window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, p)
        QTest.qWait(40)

    def hover(self, where):
        p = where if isinstance(where, QPoint) else self.point(where)
        QTest.mouseMove(self.window, p)
        QTest.qWait(60)

    def freeze_clock(self, root):
        """Stop the 1 s clock timers and show FIXED."""
        for t in root.findChildren(QObject):
            if t.metaObject().className() == "QQmlTimer" and t.property("interval") == 1000 \
                    and t.property("repeat") and t.property("running"):
                t.setProperty("running", False)
        root.setProperty("now", FIXED)

    def still_dot(self):
        """No blinking while grabbing."""
        for d in self.items():
            if d.property("mood") is not None and d.property("blink") is not None:
                d.setProperty("animate", False)
                d.setProperty("blink", False)

    def grab(self, settle=150) -> QImage:
        QTest.qWait(settle)
        return self.window.grabWindow()

    def close(self):
        self.window.close()
        self.window.deleteLater()
        QTest.qWait(10)


def load(comp, what, initial=None):
    root = comp.createWithInitialProperties(initial or {})
    if comp.isError() or root is None:
        for e in comp.errors():
            print("  QML error:", e.toString())
        sys.exit(f"{what}: failed to load")
    QQmlEngine.setObjectOwnership(root, QQmlEngine.ObjectOwnership.CppOwnership)
    return root


# ── Splash ───────────────────────────────────────────────────────────────
class Splash(Scene):
    def __init__(self, stage=1):
        self.engine = QQmlEngine()
        self.window = QQuickWindow()
        self.window.setColor(QColor("#000000"))
        self.window.resize(W, H)
        self.comp = QQmlComponent(self.engine, QUrl.fromLocalFile(str(LNF / "contents/splash/Splash.qml")))
        self.root = load(self.comp, "splash", {"stage": stage})
        self.root.setParentItem(self.window.contentItem())
        self.root.setWidth(W)
        self.root.setHeight(H)
        self.window.show()
        QTest.qWait(50)

    def stage(self, n, wait=500):
        self.root.setProperty("stage", n)
        QTest.qWait(wait)

    def dot(self):
        return next(i for i in self.items() if i.property("mood") is not None)

    def progress(self):
        row = next(r for r in self.items("QQuickRow") if r.property("id") is None
                   and len([c for c in r.childItems() if c.inherits("QQuickRectangle")]) == 5)
        return [c for c in row.childItems() if c.inherits("QQuickRectangle")]


def test_splash():
    print("splash (ksplashqml)")
    s = Splash(stage=1)
    content = s.root.childItems()[0]
    check(content.opacity() == 0, "stage 1: nothing shown before the window manager is up")
    s.stage(2, wait=1000)
    check(content.opacity() == 1, "stage 2: fades in")
    check("MONO SLATE" in s.texts() and "STARTING PLASMA" in s.texts(), "wordmark and caption")
    word = s.text_item("MONO SLATE")
    check(QQmlProperty.read(word, "font.family") == "Doto", "wordmark in Doto")
    dot = s.dot()
    centre = dot.mapToScene(QPointF(dot.width() / 2, 0)).x()
    check(abs(centre - W / 2) <= 1, f"Dot centred ({centre:.0f})")
    moods = {}
    for n in (2, 3, 4, 5):
        s.stage(n)
        bars = s.progress()
        widths = [round(b.width()) for b in bars]
        colors = [hexcolor(QQmlProperty.read(b, "color")) for b in bars]
        want_w = [6] * (n - 1) + [22] + [6] * (5 - n)
        want_c = [TEXT] * (n - 1) + [ACCENT] + [BORDER] * (5 - n)
        check(widths == want_w and colors == want_c, f"stage {n}: progress {widths}")
        moods[n] = s.dot().property("mood")
    check(moods == {2: "sleep", 3: "awake", 4: "awake", 5: "happy"}, f"Dot wakes up on the way {moods}")
    s.stage(4)
    s.still_dot()
    image = s.grab()
    s.close()
    return image


# ── Logout ───────────────────────────────────────────────────────────────
class Logout(Scene):
    def __init__(self, sdtype=-1, size=(W, H), maysd=True, can_logout=True, suspend=True, hibernate=True,
                 updates=False, firmware=False, uefi=False, boot_menu=False, boot_entry="", others=0):
        kdemocks.SessionsModel.OTHERS = others
        self.engine = QQmlEngine()
        ctx = self.engine.rootContext()
        ctx.setContextObject(mocks.LOCALIZED)
        self.types = kdemocks.property_map(self.engine, kdemocks.SHUTDOWN_TYPES)
        self.spd = kdemocks.property_map(self.engine, {
            "StandbyState": suspend, "SuspendState": suspend, "HibernateState": hibernate})
        values = {
            "maysd": maysd, "sdtype": sdtype, "ShutdownType": self.types, "spdMethods": self.spd,
            "canLogout": can_logout, "rebootToFirmwareSetup": firmware, "isUefi": uefi,
            "rebootToBootLoaderMenu": boot_menu, "rebootToBootLoaderEntry": boot_entry,
            "softwareUpdatePending": updates, "bootManager": "None", "choose": False,
            "screenGeometry": QRect(0, 0, *size),
        }
        for k, v in values.items():
            ctx.setContextProperty(k, v)
        self.window = QQuickWindow()
        self.window.setColor(QColor(0, 0, 0, 0))
        self.window.resize(*size)
        self.comp = QQmlComponent(self.engine, QUrl.fromLocalFile(str(LNF / "contents/logout/Logout.qml")))
        self.root = load(self.comp, "logout")
        self.calls = []
        for name in kdemocks.LOGOUT_SIGNALS:
            getattr(self.root, name).connect(functools.partial(self.record, name))
        self.root.setParentItem(self.window.contentItem())
        self.window.show()
        self.window.requestActivate()
        QTest.qWait(700)

    def record(self, name, *args):
        self.calls.append((name, *args))

    def tiles(self):
        return [t for t in self.items() if t.property("action") is not None and t.property("reveal") is not None]

    def labels(self):
        return [js(t.property("action"))["label"] for t in self.tiles()]

    def tile(self, label):
        return next(t for t in self.tiles() if js(t.property("action"))["label"] == label)

    def hint(self):
        return self.texts()[-1]


def test_logout():
    print("logout screen (ksmserver-logout-greeter)")
    g = Logout()
    check(g.labels() == ["Lock", "Log out", "Suspend", "Hibernate", "Restart", "Shut down"],
          f"all actions {g.labels()}")
    check(g.root.property("progress") == 1 and all(t.opacity() == 1 for t in g.tiles()),
          "entrance finished: scrim and tiles in")
    texts = g.texts()
    check("GENTOO  ·  USER" in texts, "host and user under the clock")
    check(g.hint() == "← →  SELECT    ↵  RUN    L E U H R S  SHORTCUTS    ESC  CANCEL", f"key hints {g.hint()!r}")
    check(all(t.childItems()[1].isVisible() and not t.childItems()[2].isVisible() for t in g.tiles()),
          "Nerd Font glyphs, not icon-theme icons")
    first = g.tiles()[0]
    check(first.property("selected") and hexcolor(first.property("color")) == TEXT, "first tile selected, inverted")

    g.key(Qt.Key.Key_L)
    check(g.calls == [("lockScreenRequested",)], f"L locks {g.calls}")
    g.calls.clear()
    g.key(Qt.Key.Key_E)
    check(g.calls == [] and g.root.property("armed") == "logout", "E arms log out")
    check(g.tile("Log out").property("armed") and "CONFIRM" in g.texts(), "armed tile asks to CONFIRM")
    QTest.qWait(200)
    check(hexcolor(g.tile("Log out").property("color")) == ACCENT, "armed tile is red")
    check(g.hint() == "PRESS AGAIN TO LOG OUT", f"hint asks again {g.hint()!r}")
    g.key(Qt.Key.Key_E)
    check(g.calls == [("logoutRequested",)], f"E again logs out {g.calls}")
    g.calls.clear()
    g.key(Qt.Key.Key_U)
    g.key(Qt.Key.Key_H)
    check(g.calls == [("suspendRequested", 2), ("suspendRequested", 4)], f"U suspends, H hibernates {g.calls}")
    g.calls.clear()
    g.key(Qt.Key.Key_R)
    QTest.qWait(3150)
    check(g.root.property("armed") == "" and g.calls == [], "an armed action disarms after 3 s")
    g.key(Qt.Key.Key_R)
    g.key(Qt.Key.Key_R)
    g.key(Qt.Key.Key_S)
    g.key(Qt.Key.Key_S)
    check(g.calls == [("rebootRequested",), ("haltRequested",)], f"R R restarts, S S shuts down {g.calls}")
    g.calls.clear()
    g.key(Qt.Key.Key_R)
    g.key(Qt.Key.Key_S)
    check(g.root.property("armed") == "shutdown" and g.calls == [], "another key re-arms, nothing runs")
    g.key(Qt.Key.Key_Right)
    check(g.root.property("armed") == "", "moving disarms")

    g.root.setProperty("current", 0)
    g.key(Qt.Key.Key_Right)
    check(g.root.property("current") == 1, "→ selects the next tile")
    g.key(Qt.Key.Key_Left)
    g.key(Qt.Key.Key_Left)
    check(g.root.property("current") == 5, "← wraps to the last")
    g.key(Qt.Key.Key_Tab)
    check(g.root.property("current") == 0, "Tab moves on")
    g.key(Qt.Key.Key_Return)
    check(g.calls == [("lockScreenRequested",)], f"Return runs the selected tile {g.calls}")
    g.calls.clear()
    g.key(Qt.Key.Key_Right)
    g.key(Qt.Key.Key_Space)
    check(g.root.property("armed") == "logout" and g.calls == [], "Space arms the selected tile")
    g.key(Qt.Key.Key_Space)
    check(g.calls == [("logoutRequested",)], "Space again runs it")
    g.calls.clear()

    g.hover(g.tile("Restart"))
    check(g.root.property("current") == 4, "hover selects")
    g.click(g.tile("Restart"))
    check(g.root.property("armed") == "reboot" and g.calls == [], "click arms restart")
    g.click(g.tile("Restart"))
    check(g.calls == [("rebootRequested",)], "second click restarts")
    g.calls.clear()
    g.click(g.tile("Suspend"))
    check(g.calls == [("suspendRequested", 2)], "click suspends at once")
    g.calls.clear()
    a, b = g.tiles()[0], g.tiles()[1]
    gap = QPoint(int((g.point(a).x() + a.width() / 2 + g.point(b).x() - b.width() / 2) / 2), g.point(a).y())
    g.click(gap)
    check(g.calls == [], "a click between tiles does nothing")
    g.click(QPoint(40, 40))
    check(g.calls == [("cancelRequested",)], "a click outside cancels")
    g.calls.clear()
    g.key(Qt.Key.Key_Escape)
    g.key(Qt.Key.Key_C)
    check(g.calls == [("cancelRequested",), ("cancelRequested",)], "Esc and C cancel")
    check(not any("IN " in t and t.endswith(" S") for t in g.texts()), "no countdown when choosing")
    g.hover(QPoint(5, 5))
    g.root.setProperty("current", 0)
    g.root.setProperty("armed", "")
    g.freeze_clock(g.root)
    image = g.grab(400)
    g.close()

    # One action asked for: it and Cancel, a countdown, no arming.
    g = Logout(sdtype=1)
    check(g.labels() == ["Restart now", "Cancel"], f"restart asked for {g.labels()}")
    check("RESTARTING IN 30 S" in g.texts(), "30 s countdown")
    QTest.qWait(1050)
    check("RESTARTING IN 29 S" in g.texts(), "counts down")
    check(g.hint() == "ANY KEY STOPS THE TIMER    ESC  CANCEL", "hint: any key stops it")
    g.key(Qt.Key.Key_Right)
    check(not g.root.property("counting") and not any(t.startswith("RESTARTING") for t in g.texts()),
          "a key stops the countdown")
    remaining = g.root.property("remaining")
    QTest.qWait(1100)
    check(g.root.property("remaining") == remaining and g.calls == [], "stopped stays stopped")
    g.key(Qt.Key.Key_Left)
    g.key(Qt.Key.Key_Return)
    check(g.calls == [("rebootRequested",)], f"Return restarts at once {g.calls}")
    g.close()

    g = Logout(sdtype=2, others=1)
    check(g.labels() == ["Shut down now", "Cancel"], f"shut down asked for {g.labels()}")
    notice = next((t for t in g.items("QQuickText") if "OTHER USER" in t.property("text")), None)
    check(notice is not None and shown(notice)
          and notice.property("text") == "1 OTHER USER IS LOGGED IN  ·  THEIR UNSAVED WORK MAY BE LOST"
          and hexcolor(notice.property("color")) == WARN, "warns about another logged-in user")
    g.root.setProperty("remaining", 1)
    QTest.qWait(1100)
    check(g.calls == [("haltRequested",)], f"runs by itself when the countdown ends {g.calls}")
    g.close()

    g = Logout(sdtype=3, others=2)
    check(g.labels() == ["Log out now", "Cancel"], f"log out asked for {g.labels()}")
    check(not any("OTHER USERS" in t for t in g.texts()), "no other-users warning for a log out")
    check("LOGGING OUT IN 30 S" in g.texts(), "log out countdown")
    g.key(Qt.Key.Key_C)
    check(g.calls == [("cancelRequested",)], "C cancels")
    g.close()

    g = Logout(sdtype=0)
    check(g.labels() == ["Log out now", "Cancel"], "ShutdownTypeNone asks for a log out")
    g.close()

    # Offline updates waiting.
    g = Logout(updates=True)
    check(g.labels() == ["Lock", "Log out", "Suspend", "Hibernate", "Update + restart", "Restart",
                         "Update + shut down", "Shut down"], f"update variants {g.labels()}")
    g.key(Qt.Key.Key_R)
    g.key(Qt.Key.Key_R)
    g.key(Qt.Key.Key_S)
    g.key(Qt.Key.Key_S)
    check(g.calls == [("rebootUpdateRequested",), ("haltUpdateRequested",)], f"R and S install updates {g.calls}")
    g.calls.clear()
    g.click(g.tile("Restart"))
    g.click(g.tile("Restart"))
    g.click(g.tile("Shut down"))
    g.click(g.tile("Shut down"))
    check(g.calls == [("rebootRequested",), ("haltRequested",)], f"plain restart/shut down skip them {g.calls}")
    g.close()

    g = Logout(sdtype=1, updates=True)
    check(g.labels() == ["Update + restart", "Restart now", "Cancel"]
          and "INSTALLING UPDATES, RESTARTING IN 30 S" in g.texts(), f"asked restart with updates {g.labels()}")
    g.close()

    g = Logout(maysd=False, can_logout=False, suspend=False, hibernate=False)
    check(g.labels() == ["Lock"] and "← →  SELECT    ↵  RUN    L  SHORTCUTS    ESC  CANCEL" == g.hint(),
          "only what the system allows")
    g.key(Qt.Key.Key_S)
    check(g.calls == [], "keys of hidden actions do nothing")
    g.close()

    g = Logout(firmware=True, uefi=True, boot_menu=True, boot_entry="Gentoo 6.18")
    for n in ("RESTARTING ENTERS THE UEFI FIRMWARE SETUP", "RESTARTING SHOWS THE BOOT MENU",
              "RESTARTING STARTS GENTOO 6.18"):
        check(n in g.texts(), f"notice: {n.lower()}")
    g.close()

    g = Logout(updates=True, size=(800, 600))
    column = next(c for c in g.items("QQuickColumn") if c.property("scale") != 1)
    check(column.width() * column.property("scale") <= 800 - 48, "narrow screen: tiles scale down to fit")
    g.close()
    return image


# ── SDDM ─────────────────────────────────────────────────────────────────
USERS = [
    {"name": "alex", "realName": "Alex", "homeDir": "/home/alex", "icon": "", "needsPassword": True},
    {"name": "user", "realName": "User", "homeDir": "/home/user", "icon": "", "needsPassword": True},
]
SESSIONS = [
    {"directory": "/usr/share/wayland-sessions", "file": "hyprland.desktop", "type": "", "name": "Hyprland",
     "exec": "Hyprland", "comment": ""},
    {"directory": "/usr/share/wayland-sessions", "file": "plasma.desktop", "type": "", "name": "Plasma (Wayland)",
     "exec": "startplasma-wayland", "comment": ""},
    {"directory": "/usr/share/xsessions", "file": "plasmax11.desktop", "type": "", "name": "Plasma (X11)",
     "exec": "startplasma-x11", "comment": ""},
]


class Login(Scene):
    def __init__(self, users=USERS, last_user=1, sessions=SESSIONS, last_session=1,
                 layouts=(("us", "English (US)"), ("hr", "Croatian")), theme=SDDM, **power):
        self.proxy = kdemocks.GreeterProxy(**power)
        self.users = kdemocks.UserModel(users, last_user, users[last_user]["name"] if users else "")
        self.sessions = kdemocks.SessionModel(sessions, last_session)
        self.keyboard = kdemocks.KeyboardModel(list(layouts))
        self.config = kdemocks.ThemeConfig(theme / "theme.conf")
        self.engine = QQmlEngine()
        self.window = self.view = QQuickView(self.engine, None)
        ctx = self.view.rootContext()
        for k, v in (("sessionModel", self.sessions), ("screenModel", None), ("userModel", self.users),
                     ("config", self.config), ("sddm", self.proxy), ("keyboard", self.keyboard),
                     ("primaryScreen", True), ("__sddm_errors", "")):
            ctx.setContextProperty(k, v)
        self.view.setResizeMode(QQuickView.ResizeMode.SizeRootObjectToView)
        self.view.resize(W, H)
        self.view.setSource(QUrl.fromLocalFile(str(theme / "Main.qml")))
        if self.view.status() != QQuickView.Status.Ready:
            for e in self.view.errors():
                print("  QML error:", e.toString())
            sys.exit("sddm theme: failed to load")
        self.root = self.view.rootObject()
        self.view.show()
        self.view.requestActivate()
        QTest.qWait(300)

    def fields(self):
        return [f for f in self.items() if f.property("placeholder") is not None and f.property("secret") is not None]

    def password(self):
        return next(f for f in self.fields() if f.property("secret"))

    def user_field(self):
        return next(f for f in self.fields() if not f.property("secret"))

    def input(self, field):
        return next(i for i in field.childItems() if i.inherits("QQuickTextInput"))

    def dots(self):
        row = next(r for r in self.items("QQuickRow") if r.parentItem() is self.password())
        return len([c for c in row.childItems() if c.inherits("QQuickRectangle")])

    def type(self, text):
        for ch in text:
            QTest.keyClick(self.window, ch)
        QTest.qWait(30)

    def buttons(self):
        """Power buttons: Repeater delegates with an action as modelData."""
        out = []
        for b in self.items("QQuickRectangle"):
            data = js(b.property("modelData"))
            if isinstance(data, dict) and "label" in data:
                out.append((data["label"], b))
        return out

    def button(self, label):
        return next(b for name, b in self.buttons() if name == label)


def test_sddm():
    print("SDDM login (mono-slate)")
    g = Login()
    check(g.root.property("userName") == "user" and "‹  user  ›" in g.texts(), "last user picked, in red")
    check(hexcolor(g.text_item("‹  user  ›").property("color")) == ACCENT, "the user is the one red text")
    check("GENTOO" in g.texts() and "PLASMA (WAYLAND)" in g.texts() and "US" in g.texts(),
          f"dot-matrix row: host · session · layout {g.texts()}")
    check(len(g.fields()) == 2 and not g.user_field().isVisible(), "listed users: no name field")
    pw = g.password()
    check(g.input(pw).property("activeFocus"), "password field has focus")
    check("PASSWORD" in g.texts() and g.dots() == 0, "empty field shows PASSWORD")
    dot = next(i for i in g.items() if i.property("mood") is not None)
    check(dot.property("mood") == "sleep", "Dot sleeps")
    g.type("secret")
    check(g.dots() == 6 and "PASSWORD" not in g.texts(), "typed characters show as dots")
    shown_text = g.input(pw).property("displayText")
    check(QQmlProperty.read(g.input(pw), "color") == QColor(0, 0, 0, 0)
          and shown_text != "secret" and len(shown_text) == 6, "the text itself is never drawn (masked too)")
    check(dot.property("mood") == "awake", "Dot wakes while you type")

    g.key(Qt.Key.Key_Down)
    check(g.root.property("sessionIndex") == 2 and "PLASMA (X11)" in g.texts(), "↓ next session")
    g.key(Qt.Key.Key_Up)
    g.key(Qt.Key.Key_Up)
    check(g.root.property("sessionIndex") == 0 and "HYPRLAND" in g.texts(), "↑ previous session")
    g.key(Qt.Key.Key_Up)
    check(g.root.property("sessionIndex") == 2, "sessions wrap")
    g.click(g.text_item("PLASMA (X11)"))
    check(g.root.property("sessionIndex") == 0, "click the session for the next one")
    g.click(g.text_item("US"))
    check("HR" in g.texts() and g.keyboard.currentLayout == 1, "click the layout to switch it")
    check(g.dots() == 6, "the password survives session and layout changes")

    g.key(Qt.Key.Key_Return)
    check(g.proxy.calls == [("login", "user", "secret", 0)], f"↵ logs in with user, password, session {g.proxy.calls}")
    check(g.root.property("busy") and hexcolor(QQmlProperty.read(pw, "border.color")) != ACCENT, "checking")
    g.key(Qt.Key.Key_Return)
    check(len(g.proxy.calls) == 1, "no second attempt while checking")
    g.proxy.loginFailed.emit()
    QTest.qWait(250)
    check("INCORRECT" in g.texts() and g.dots() == 0, "failure: field cleared, INCORRECT")
    check(hexcolor(QQmlProperty.read(pw, "border.color")) == ACCENT, "failure: red outline")
    check(hexcolor(g.text_item("INCORRECT").property("color")) == ACCENT, "failure: red placeholder")
    check(g.input(pw).property("activeFocus"), "focus stays in the field")
    g.type("x")
    QTest.qWait(250)
    check(not g.root.property("failed") and hexcolor(QQmlProperty.read(pw, "border.color")) == BORDER,
          "typing again clears the failure")

    g.keyboard.capsLock = True
    QTest.qWait(250)
    check("CAPS LOCK" in g.texts() and hexcolor(QQmlProperty.read(pw, "border.color")) == WARN,
          "caps lock: amber outline and a note")
    g.keyboard.capsLock = False
    g.proxy.informationMessage.emit("Your password expires in 3 days")
    QTest.qWait(50)
    check("YOUR PASSWORD EXPIRES IN 3 DAYS" in g.texts(), "PAM messages under the field")

    g.key(Qt.Key.Key_Tab)
    check(g.root.property("userName") == "alex" and g.dots() == 0, "Tab: next user, password cleared")
    g.key(Qt.Key.Key_Backtab, Qt.KeyboardModifier.ShiftModifier)
    check(g.root.property("userName") == "user", "Shift+Tab: previous user")
    g.click(g.text_item("‹  user  ›"))
    check(g.root.property("userName") == "alex", "click the user for the next one")
    check("↵  LOG IN    ↑ ↓  SESSION    TAB  USER" in g.texts(), "key hints")

    check([name for name, _ in g.buttons()] == ["SLEEP", "RESTART", "SHUT DOWN"], "power buttons")
    g.click(g.button("RESTART"))
    check(g.proxy.calls[-1][0] == "login" and g.root.property("armed") == "reboot" and "CONFIRM" in g.texts(),
          "restart asks for a second click")
    g.click(g.button("RESTART"))
    check(g.proxy.calls[-1] == ("reboot",), "second click restarts")
    g.click(g.button("SHUT DOWN"))
    QTest.qWait(3100)
    check(g.root.property("armed") == "" and g.proxy.calls[-1] == ("reboot",), "disarms after 3 s")
    g.click(g.button("SLEEP"))
    check(g.proxy.calls[-1] == ("suspend",), "sleep at once")
    g.click(g.button("SHUT DOWN"))
    g.click(g.button("SHUT DOWN"))
    check(g.proxy.calls[-1] == ("powerOff",), "shut down after confirming")
    g.proxy.loginSucceeded.emit()
    g.close()

    g = Login(power=False, reboot=False, suspend=False, layouts=(("us", "English (US)"),), sessions=SESSIONS[:1],
              last_session=0, users=USERS[1:], last_user=0)
    check(g.buttons() == [], "no power buttons the system doesn't allow")
    check("US" not in g.texts() and "user" in g.texts() and "↵  LOG IN" in g.texts(),
          "one layout, one user, one session: no layout, no arrows, no hints for them")
    g.close()

    # No users listed: type the name.
    g = Login(users=[], last_user=0)
    uf = g.user_field()
    check(uf.isVisible() and g.input(uf).property("activeFocus") and "USER" in g.texts(), "name field first")
    g.type("alex")
    g.key(Qt.Key.Key_Tab)
    check(g.input(g.password()).property("activeFocus"), "Tab goes to the password")
    g.key(Qt.Key.Key_Backtab, Qt.KeyboardModifier.ShiftModifier)
    check(g.input(uf).property("activeFocus"), "Shift+Tab goes back to the name")
    g.key(Qt.Key.Key_Return)
    g.type("pw")
    g.key(Qt.Key.Key_Return)
    check(g.proxy.calls == [("login", "alex", "pw", 1)], f"logs in as the typed user {g.proxy.calls}")
    g.close()

    # As plasma/sddm.sh installs it: fonts and the background copied in.
    tmp = Path(tempfile.mkdtemp())
    theme = tmp / "mono-slate"
    shutil.copytree(SDDM, theme, ignore=shutil.ignore_patterns("preview.png"))
    fonts = Path.home() / ".local/share/fonts"
    (theme / "fonts").mkdir()
    for src, dst in (("Doto.ttf", "display"), ("SpaceMono-Regular.ttf", "mono"),
                     ("SpaceMono-Bold.ttf", "mono-bold"), ("SymbolsNerdFontMono-Regular.ttf", "icons")):
        if (fonts / src).exists():
            shutil.copy(fonts / src, theme / "fonts" / f"{dst}.ttf")
    img = QImage(64, 36, QImage.Format.Format_RGB32)
    img.fill(QColor("#202020"))
    img.save(str(theme / "background.png"))
    (theme / "theme.conf.user").write_text("[General]\nbackground=background.png\n"
                                           "fonts=display mono mono-bold icons\n")
    g = Login(theme=theme)
    loaders = [o for o in g.root.findChildren(QObject) if o.metaObject().className() == "QQuickFontLoader"]
    names = [lo.property("name") for lo in loaders]
    check(names == ["Doto", "Space Mono", "Space Mono", "Symbols Nerd Font Mono"],
          f"bundled fonts load from fonts/ {names}")
    bg = next(i for i in g.items("QQuickImage") if i.parentItem() is g.root)
    QTest.qWait(200)
    check(bg.property("implicitWidth") == 64 and bg.isVisible(), "background picture from theme.conf.user")
    g.close()
    (theme / "theme.conf.user").write_text(f"[General]\nbackground={theme / 'background.png'}\n")
    g = Login(theme=theme)
    bg = next(i for i in g.items("QQuickImage") if i.parentItem() is g.root)
    QTest.qWait(200)
    check(bg.property("implicitWidth") == 64 and bg.isVisible(), "absolute background path")
    g.close()
    shutil.rmtree(tmp)

    g = Login()
    g.freeze_clock(g.root)
    g.still_dot()
    image = g.grab(300)
    g.close()
    return image


# ── Pictures ─────────────────────────────────────────────────────────────
def desktop(image: QImage) -> QImage:
    """The logout screen over a dot-grid desktop (it dims a blurred one)."""
    out = QImage(image.size(), QImage.Format.Format_RGB32)
    out.fill(QColor("#151515"))
    p = QPainter(out)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.setPen(Qt.PenStyle.NoPen)
    p.setBrush(QColor("#2a2a2a"))
    step = 24
    for y in range(step // 2, out.height(), step):
        for x in range(step // 2, out.width(), step):
            p.drawEllipse(QPointF(x, y), 1.6, 1.6)
    p.drawImage(QPointF(0, 0), image)
    p.end()
    return out


def scaled(image: QImage, w: int) -> QImage:
    return image.scaledToWidth(w, Qt.TransformationMode.SmoothTransformation)


def save(image: QImage, path: Path, quality=-1):
    path.parent.mkdir(parents=True, exist_ok=True)
    if not image.save(str(path), quality=quality):
        sys.exit(f"could not write {path}")
    print(f"wrote {path.relative_to(REPO)}")


def main():
    qInstallMessageHandler(on_message)
    app = QGuiApplication(sys.argv)  # noqa: F841
    mocks.register()
    kdemocks.register()
    splash = test_splash()
    logout = test_logout()
    login = test_sddm()
    if WARNINGS:
        print("QML warnings:")
        for w in WARNINGS:
            print("  ", w)
        FAILURES.append("QML warnings")
    if FAILURES:
        sys.exit(f"{len(FAILURES)} failed")
    print("all passed")
    if "--no-png" not in sys.argv:
        logout = desktop(logout)
        save(splash, DOCS / "preview-splash.png")
        save(logout, DOCS / "preview-logout.png")
        save(login, DOCS / "preview-sddm.png")
        save(scaled(splash, 640), LNF / "contents/previews/preview.png")
        save(scaled(splash, 640), LNF / "contents/previews/splash.png")
        save(logout.convertToFormat(QImage.Format.Format_RGB32), LNF / "contents/previews/fullscreenpreview.jpg", 88)
        save(scaled(login, 960), SDDM / "preview.png")


if __name__ == "__main__":
    main()
