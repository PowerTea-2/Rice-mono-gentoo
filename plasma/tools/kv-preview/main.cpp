// Offscreen widget gallery for previewing the MonoSlate Kvantum theme.
// Development aid only; see plasma/tools/kv-preview.sh.
//
// usage: kv-preview <out.png>
#include <QApplication>
#include <QCheckBox>
#include <QComboBox>
#include <QGroupBox>
#include <QHBoxLayout>
#include <QHeaderView>
#include <QLabel>
#include <QLineEdit>
#include <QListWidget>
#include <QMainWindow>
#include <QMenu>
#include <QMenuBar>
#include <QPainter>
#include <QProgressBar>
#include <QPushButton>
#include <QRadioButton>
#include <QScrollBar>
#include <QSlider>
#include <QSpinBox>
#include <QStyle>
#include <QTabWidget>
#include <QTimer>
#include <QToolBar>
#include <QToolButton>
#include <QTreeWidget>
#include <QVBoxLayout>

static QWidget *gallery()
{
    auto *main = new QMainWindow;
    main->setWindowTitle("Gallery");
    auto *mb = main->menuBar();
    mb->addMenu("File");
    mb->addMenu("Edit");
    mb->addMenu("View");

    auto *tb = main->addToolBar("Main");
    tb->setToolButtonStyle(Qt::ToolButtonTextBesideIcon);
    tb->addAction(main->style()->standardIcon(QStyle::SP_ArrowBack), "Back");
    tb->addAction(main->style()->standardIcon(QStyle::SP_ArrowForward), "Forward");
    tb->addSeparator();
    auto *toggled = tb->addAction(main->style()->standardIcon(QStyle::SP_FileDialogDetailedView), "Details");
    toggled->setCheckable(true);
    toggled->setChecked(true);
    tb->addAction(main->style()->standardIcon(QStyle::SP_FileDialogListView), "List");

    auto *central = new QWidget;
    auto *grid = new QHBoxLayout(central);

    auto *left = new QVBoxLayout;
    auto *row = new QHBoxLayout;
    auto *b1 = new QPushButton("Apply");
    b1->setDefault(true);
    row->addWidget(b1);
    row->addWidget(new QPushButton("Cancel"));
    auto *b3 = new QPushButton("Toggled");
    b3->setCheckable(true);
    b3->setChecked(true);
    row->addWidget(b3);
    auto *b4 = new QPushButton("Disabled");
    b4->setEnabled(false);
    row->addWidget(b4);
    left->addLayout(row);

    auto *combo = new QComboBox;
    combo->addItems({"Noto Sans", "Space Mono", "Doto"});
    left->addWidget(combo);
    auto *edit = new QLineEdit;
    edit->setPlaceholderText("Search…");
    left->addWidget(edit);
    auto *edit2 = new QLineEdit("~/src/rice-mono-gentoo");
    left->addWidget(edit2);
    auto *spin = new QSpinBox;
    spin->setValue(42);
    left->addWidget(spin);

    auto *checks = new QHBoxLayout;
    auto *c1 = new QCheckBox("Off");
    auto *c2 = new QCheckBox("On");
    c2->setChecked(true);
    auto *c3 = new QCheckBox("Partial");
    c3->setTristate(true);
    c3->setCheckState(Qt::PartiallyChecked);
    auto *c4 = new QCheckBox("Disabled");
    c4->setEnabled(false);
    checks->addWidget(c1);
    checks->addWidget(c2);
    checks->addWidget(c3);
    checks->addWidget(c4);
    left->addLayout(checks);

    auto *radios = new QHBoxLayout;
    auto *r1 = new QRadioButton("One");
    auto *r2 = new QRadioButton("Two");
    r2->setChecked(true);
    radios->addWidget(r1);
    radios->addWidget(r2);
    left->addLayout(radios);

    auto *slider = new QSlider(Qt::Horizontal);
    slider->setValue(60);
    left->addWidget(slider);
    auto *progress = new QProgressBar;
    progress->setValue(42);
    left->addWidget(progress);

    auto *group = new QGroupBox("Group");
    auto *gl = new QVBoxLayout(group);
    gl->addWidget(new QLabel("Labels use the window text colour."));
    left->addWidget(group);
    left->addStretch();
    grid->addLayout(left, 1);

    auto *tabs = new QTabWidget;
    auto *tree = new QTreeWidget;
    tree->setHeaderLabels({"Name", "Size", "Modified"});
    for (const char *n : {"Desktop", "Documents", "Music", "Pictures", "Videos", "src", "notes.md"}) {
        auto *it = new QTreeWidgetItem(tree, {n, "4 KiB", "Today"});
        if (QString(n) == "src") {
            new QTreeWidgetItem(it, {"rice-mono-gentoo", "—", "Today"});
            it->setExpanded(true);
        }
    }
    tree->setCurrentItem(tree->topLevelItem(2));
    tabs->addTab(tree, "Files");
    tabs->addTab(new QListWidget, "Recent");
    tabs->addTab(new QWidget, "Trash");
    grid->addWidget(tabs, 1);

    main->setCentralWidget(central);
    main->resize(820, 420);
    return main;
}

static QMenu *demoMenu()
{
    auto *m = new QMenu;
    m->addAction("Create New");
    auto *paste = m->addAction("Paste Clipboard Contents…");
    paste->setShortcut(QKeySequence("Ctrl+V"));
    auto *undo = m->addAction("Undo");
    undo->setEnabled(false);
    auto *sub = m->addMenu("Icons");
    sub->addAction("Large");
    m->addSeparator();
    auto *check = m->addAction("Lock Widgets");
    check->setCheckable(true);
    check->setChecked(true);
    m->addAction("Desktop and Wallpaper");
    m->setActiveAction(paste);
    return m;
}

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    if (argc < 2) return 2;
    const QString out = argv[1];

    auto *active = gallery();
    active->move(0, 0);
    active->show();
    QApplication::setActiveWindow(active);
    auto *inactive = gallery();
    inactive->move(900, 0);
    inactive->show();
    auto *menu = demoMenu();
    menu->popup(QPoint(0, 500));

    QTimer::singleShot(400, [&]() {
        QApplication::setActiveWindow(active);
        static_cast<QTreeWidget *>(active->findChild<QTabWidget *>()->widget(0))->setFocus();
        active->findChildren<QLineEdit *>().at(1)->setFocus();
        menu->setActiveAction(menu->actions().at(1));
        QTimer::singleShot(300, [&]() {
            const QPixmap a = active->grab();
            QApplication::setActiveWindow(menu);
            const QPixmap i = inactive->grab();
            const QPixmap m = menu->grab();
            QImage img(a.width() + 20 + m.width(), a.height() * 2 + 20, QImage::Format_ARGB32);
            img.fill(QColor("#2b2e33"));
            QPainter p(&img);
            p.drawPixmap(0, 0, a);
            p.drawPixmap(0, a.height() + 20, i);
            p.drawPixmap(a.width() + 20, 0, m);
            p.end();
            img.save(out);
            QApplication::quit();
        });
    });
    return app.exec();
}
