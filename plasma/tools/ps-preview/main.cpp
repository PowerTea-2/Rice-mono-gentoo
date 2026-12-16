// Offscreen preview of the MonoSlate Plasma Style: draws mock panels, popups
// and task buttons with the generated SVG frames, following KSvg::FrameSvg's
// rules (stretched centre, tiled borders unless hint-stretch-borders, margins
// from hint-*-margin). Development aid only; Plasma itself isn't needed.
#include <QFile>
#include <QFont>
#include <QGuiApplication>
#include <QHash>
#include <QImage>
#include <QPainter>
#include <QSvgRenderer>
#include <QTransform>
#include <cmath>
#include <memory>

static QString g_theme;
static const qreal DPR = 2;

static QSvgRenderer *svg(const QString &name)
{
    static QHash<QString, std::shared_ptr<QSvgRenderer>> cache;
    if (!cache.contains(name)) {
        auto r = std::make_shared<QSvgRenderer>(g_theme + "/" + name + ".svg");
        if (!r->isValid())
            qFatal("missing %s", qPrintable(name));
        cache.insert(name, r);
    }
    return cache.value(name).get();
}

static QRectF bounds(QSvgRenderer *r, const QString &id)
{
    if (!r->elementExists(id))
        return {};
    return r->transformForElement(id).mapRect(r->boundsOnElement(id));
}

enum Border { Top = 1, Bottom = 2, Left = 4, Right = 8, All = 15 };

struct Frame {
    QSvgRenderer *r;
    QString p; // "prefix-" or ""
    int enabled;
    qreal t = 0, b = 0, l = 0, rt = 0;
    Frame(const QString &file, QStringList prefixes, int en = All) : r(svg(file)), enabled(en)
    {
        prefixes << QString();
        for (const QString &pre : prefixes) {
            QString cand = pre.isEmpty() ? QString() : pre + "-";
            if (r->elementExists(cand + "center")) { p = cand; break; }
        }
        if (en & Top) t = bounds(r, p + "top").height();
        if (en & Bottom) b = bounds(r, p + "bottom").height();
        if (en & Left) l = bounds(r, p + "left").width();
        if (en & Right) rt = bounds(r, p + "right").width();
    }
    qreal margin(const char *side, qreal border) const
    {
        QRectF h = bounds(r, p + QString("hint-%1-margin").arg(side));
        if (!h.isValid() && !h.isNull()) return border;
        if (h.isNull() && !r->elementExists(p + QString("hint-%1-margin").arg(side))) return border;
        return (QString(side) == "top" || QString(side) == "bottom") ? h.height() : h.width();
    }
    QMarginsF margins() const
    {
        return {enabled & Left ? margin("left", l) : 0, enabled & Top ? margin("top", t) : 0,
                enabled & Right ? margin("right", rt) : 0, enabled & Bottom ? margin("bottom", b) : 0};
    }
    void piece(QPainter &g, const QString &id, const QRectF &rc, bool tile) const
    {
        if (rc.width() <= 0 || rc.height() <= 0 || !r->elementExists(id)) return;
        if (!tile) { r->render(&g, id, rc); return; }
        QSizeF nat = bounds(r, id).size();
        QPixmap px(QSize(std::ceil(nat.width() * DPR), std::ceil(nat.height() * DPR)));
        px.fill(Qt::transparent);
        { QPainter pp(&px); r->render(&pp, id, QRectF(QPointF(), px.size())); }
        px.setDevicePixelRatio(DPR);
        g.drawTiledPixmap(rc, px);
    }
    void draw(QPainter &g, const QRectF &rc) const
    {
        bool stretch = r->elementExists("hint-stretch-borders") || r->elementExists(p + "hint-stretch-borders");
        qreal x0 = rc.left(), x1 = rc.left() + l, x2 = rc.right() - rt, x3 = rc.right();
        qreal y0 = rc.top(), y1 = rc.top() + t, y2 = rc.bottom() - b, y3 = rc.bottom();
        piece(g, p + "center", QRectF(QPointF(x1, y1), QPointF(x2, y2)), false);
        if (enabled & Top) piece(g, p + "top", QRectF(QPointF(x1, y0), QPointF(x2, y1)), !stretch);
        if (enabled & Bottom) piece(g, p + "bottom", QRectF(QPointF(x1, y2), QPointF(x2, y3)), !stretch);
        if (enabled & Left) piece(g, p + "left", QRectF(QPointF(x0, y1), QPointF(x1, y2)), !stretch);
        if (enabled & Right) piece(g, p + "right", QRectF(QPointF(x2, y1), QPointF(x3, y2)), !stretch);
        if ((enabled & (Top | Left)) == (Top | Left)) piece(g, p + "topleft", QRectF(QPointF(x0, y0), QPointF(x1, y1)), false);
        if ((enabled & (Top | Right)) == (Top | Right)) piece(g, p + "topright", QRectF(QPointF(x2, y0), QPointF(x3, y1)), false);
        if ((enabled & (Bottom | Left)) == (Bottom | Left)) piece(g, p + "bottomleft", QRectF(QPointF(x0, y2), QPointF(x1, y3)), false);
        if ((enabled & (Bottom | Right)) == (Bottom | Right)) piece(g, p + "bottomright", QRectF(QPointF(x2, y2), QPointF(x3, y3)), false);
    }
};

// KWin-style shadow from shadow-* tiles around a window rect.
static void shadow(QPainter &g, const QString &file, const QRectF &w)
{
    QSvgRenderer *r = svg(file);
    auto sz = [&](const char *id) { return bounds(r, id).size(); };
    auto m = [&](const char *side) {
        QRectF h = bounds(r, QString("shadow-hint-%1-margin").arg(side));
        return (QString(side) == "top" || QString(side) == "bottom") ? h.height() : h.width();
    };
    qreal T = m("top"), B = m("bottom"), L = m("left"), R = m("right");
    QRectF o = w.adjusted(-L, -T, R, B);
    QSizeF tl = sz("shadow-topleft"), tr = sz("shadow-topright"), bl = sz("shadow-bottomleft"), br = sz("shadow-bottomright");
    r->render(&g, "shadow-topleft", QRectF(o.topLeft(), tl));
    r->render(&g, "shadow-topright", QRectF(QPointF(o.right() - tr.width(), o.top()), tr));
    r->render(&g, "shadow-bottomleft", QRectF(QPointF(o.left(), o.bottom() - bl.height()), bl));
    r->render(&g, "shadow-bottomright", QRectF(QPointF(o.right() - br.width(), o.bottom() - br.height()), br));
    r->render(&g, "shadow-top", QRectF(QPointF(o.left() + tl.width(), o.top()), QPointF(o.right() - tr.width(), o.top() + sz("shadow-top").height())));
    r->render(&g, "shadow-bottom", QRectF(QPointF(o.left() + bl.width(), o.bottom() - sz("shadow-bottom").height()), QPointF(o.right() - br.width(), o.bottom())));
    r->render(&g, "shadow-left", QRectF(QPointF(o.left(), o.top() + tl.height()), QPointF(o.left() + sz("shadow-left").width(), o.bottom() - bl.height())));
    r->render(&g, "shadow-right", QRectF(QPointF(o.right() - sz("shadow-right").width(), o.top() + tr.height()), QPointF(o.right(), o.bottom() - br.height())));
}

static const QColor TEXT("#EEEEEE"), MUTED("#707070"), SECOND("#A0A0A0");

static void label(QPainter &g, const QRectF &rc, const QString &s, const QColor &c = TEXT, int px = 13,
                  Qt::Alignment a = Qt::AlignVCenter | Qt::AlignLeft, const char *family = "Noto Sans")
{
    QFont f(family);
    f.setPixelSize(px);
    g.setFont(f);
    g.setPen(c);
    g.drawText(rc, a, s);
}

static void icon(QPainter &g, const QPointF &c, qreal s, const QColor &col)
{
    g.setPen(Qt::NoPen);
    g.setBrush(col);
    g.drawRoundedRect(QRectF(c.x() - s / 2, c.y() - s / 2, s, s), 5, 5);
    g.setBrush(QColor(255, 255, 255, 60));
    g.drawEllipse(QRectF(c.x() - s / 5, c.y() - s / 5, s / 2.5, s / 2.5));
    g.setBrush(Qt::NoBrush);
}

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    if (argc < 3) qFatal("usage: ps-preview THEME_DIR out.png");
    g_theme = argv[1];
    const QSize size(900, 560);
    QImage img(size * DPR, QImage::Format_ARGB32_Premultiplied);
    img.setDevicePixelRatio(DPR);
    QPainter g(&img);
    g.setRenderHint(QPainter::Antialiasing);
    g.setRenderHint(QPainter::SmoothPixmapTransform);
    QLinearGradient wall(0, 0, size.width(), size.height());
    wall.setColorAt(0, QColor("#2a2a2a"));
    wall.setColorAt(1, QColor("#0e0e0e"));
    g.fillRect(QRectF(QPointF(), size), wall);

    // ── Top panel (north): only the bottom border is enabled.
    Frame panel("widgets/panel-background", {}, Bottom);
    panel.draw(g, QRectF(0, 0, size.width(), 32));
    label(g, QRectF(14, 0, 300, 32), "panel-background (top panel, bottom hairline)", SECOND, 11);
    label(g, QRectF(0, 0, size.width(), 32), "21:47", TEXT, 20, Qt::AlignCenter, "Doto");

    // ── Popup with heading, list highlights, buttons, text field.
    QRectF pop(470, 48, 390, 330);
    shadow(g, "dialogs/background", pop);
    Frame dlg("dialogs/background", {});
    dlg.draw(g, pop);
    QMarginsF dm = dlg.margins();
    Frame head("widgets/plasmoidheading", {"header"});
    QRectF hr(pop.left(), pop.top(), pop.width(), 44);
    head.draw(g, hr);
    label(g, hr.adjusted(14, 0, 0, 0), "Networks  (plasmoidheading)", TEXT, 14);
    QRectF content = pop.marginsRemoved(dm).adjusted(0, 44 - dm.top(), 0, 0);
    const char *states[] = {"normal", "hover", "selected", "selected+hover", "normal"};
    const char *names[] = {"Wired connection", "Home Wi-Fi  (hover)", "Office  (selected)", "Guest  (selected+hover)", "Phone hotspot"};
    for (int i = 0; i < 5; ++i) {
        QRectF row(content.left() + 4, content.top() + 6 + i * 34, content.width() - 8, 32);
        Frame vi("widgets/viewitem", {states[i]});
        vi.draw(g, row);
        icon(g, QPointF(row.left() + 18, row.center().y()), 16, QColor("#5a5a5a"));
        label(g, row.adjusted(36, 0, 0, 0), names[i]);
    }
    qreal by = content.top() + 186;
    struct { const char *pre; const char *text; bool flat; } buttons[] = {
        {"normal", "Button", false}, {"hover", "Hover", false}, {"pressed", "Pressed", false}, {"focus", "Focus", false}};
    for (int i = 0; i < 4; ++i) {
        QRectF br(content.left() + 6 + i * 92, by, 84, 32);
        if (QString(buttons[i].pre) == "hover") {
            Frame("widgets/button", {"normal"}).draw(g, br);
            Frame("widgets/button", {"hover"}).draw(g, br);
        } else if (QString(buttons[i].pre) == "focus") {
            Frame("widgets/button", {"normal"}).draw(g, br);
            Frame("widgets/button", {"focus"}).draw(g, br);
        } else {
            Frame("widgets/button", {buttons[i].pre}).draw(g, br);
        }
        label(g, br, buttons[i].text, TEXT, 13, Qt::AlignCenter);
    }
    by += 42;
    QRectF tb1(content.left() + 6, by, 84, 30), tb2(content.left() + 98, by, 84, 30);
    Frame("widgets/button", {"toolbutton-hover"}).draw(g, tb1);
    label(g, tb1, "Tool hover", TEXT, 12, Qt::AlignCenter);
    Frame("widgets/button", {"toolbutton-pressed"}).draw(g, tb2);
    label(g, tb2, "Tool down", TEXT, 12, Qt::AlignCenter);
    QRectF le(content.left() + 190, by, 172, 30);
    Frame("widgets/lineedit", {"base"}).draw(g, le);
    Frame("widgets/lineedit", {"focus"}).draw(g, le);
    label(g, le.adjusted(10, 0, 0, 0), "Search…", MUTED, 13);

    // ── Desktop widget (widgets/background) with a tooltip.
    QRectF wid(40, 70, 260, 150);
    shadow(g, "widgets/background", wid);
    Frame bg("widgets/background", {});
    bg.draw(g, wid);
    QRectF wc = wid.marginsRemoved(bg.margins());
    label(g, QRectF(wc.left(), wc.top(), wc.width(), 22), "widgets/background", SECOND, 12);
    label(g, QRectF(wc.left(), wc.top() + 22, wc.width(), 60), "21:47", TEXT, 46, Qt::AlignLeft | Qt::AlignVCenter, "Doto");
    // Pager desktops.
    const char *pg[] = {"active", "normal", "hover", "normal"};
    for (int i = 0; i < 4; ++i)
        Frame("widgets/pager", {pg[i]}).draw(g, QRectF(wc.left() + i * 52, wc.bottom() - 30, 46, 28));

    QRectF tip(70, 250, 200, 56);
    shadow(g, "widgets/tooltip", tip);
    Frame tt("widgets/tooltip", {});
    tt.draw(g, tip);
    label(g, tip.marginsRemoved(tt.margins()).adjusted(6, 0, 0, -20), "Konsole", TEXT, 13);
    label(g, tip.marginsRemoved(tt.margins()).adjusted(6, 22, 0, 0), "widgets/tooltip", SECOND, 11);

    // ── Volume OSD: Plasma's OsdItem layout (icon, ProgressBar, percent).
    QRectF osd(60, 336, 340, 64);
    shadow(g, "dialogs/background", osd);
    Frame od("dialogs/background", {});
    od.draw(g, osd);
    QRectF oc = osd.marginsRemoved(od.margins());
    icon(g, QPointF(oc.left() + 22, oc.center().y()), 24, QColor("#5a5a5a"));
    const qreal barH = bounds(svg("widgets/bar_meter_horizontal"), "hint-bar-size").height();
    QRectF track(oc.left() + 46, oc.center().y() - barH / 2, oc.width() - 46 - 54, barH);
    Frame("widgets/bar_meter_horizontal", {"bar-inactive"}).draw(g, track);
    Frame("widgets/bar_meter_horizontal", {"bar-active"}).draw(g, QRectF(track.topLeft(), QSizeF(std::round(track.width() * 0.62), barH)));
    label(g, QRectF(track.right(), oc.top(), oc.right() - track.right(), oc.height()), "62%", TEXT, 16, Qt::AlignCenter);
    label(g, QRectF(osd.left(), osd.bottom() + 2, osd.width(), 18), "OSD: widgets/bar_meter_horizontal", SECOND, 11, Qt::AlignCenter);

    // ── Floating dock: all borders, icon-only tasks in each state.
    const char *task[] = {"", "normal", "focus", "focus-hover", "attention", "minimized", "normal-hover"};
    const char *tname[] = {"launcher", "running", "focus", "focus+hov", "attention", "minimized", "hover"};
    const int n = 7, tw = 52, th = 48;
    QRectF dock((size.width() - n * tw - 16) / 2.0, size.height() - th - 16 - 22, n * tw + 16, th + 16);
    Frame dp("widgets/panel-background", {});
    dp.draw(g, dock);
    for (int i = 0; i < n; ++i) {
        QRectF tr(dock.left() + 8 + i * tw, dock.top() + 8, tw - 2, th);
        QString base = task[i];
        QStringList pre;
        if (base.isEmpty()) pre = {};
        else pre = {"south-" + base, base};
        Frame tf("widgets/tasks", pre);
        tf.draw(g, tr);
        icon(g, tr.center(), 28, QColor(i == 4 ? "#7a3a3a" : "#4a4a4a"));
        label(g, QRectF(tr.left() - 10, dock.bottom() + 2, tr.width() + 20, 18), tname[i], SECOND, 10, Qt::AlignCenter);
    }
    // Grouped-task marker.
    svg("widgets/tasks")->render(&g, "group-expander-bottom", QRectF(dock.left() + 8 + 2 * tw + tw / 2.0 - 6.5, dock.bottom() - 19, 11, 11));
    label(g, QRectF(dock.left(), dock.top() - 20, dock.width(), 18), "floating panel + widgets/tasks", SECOND, 11, Qt::AlignCenter);

    g.end();
    if (!img.save(argv[2])) qFatal("cannot write %s", argv[2]);
    return 0;
}
