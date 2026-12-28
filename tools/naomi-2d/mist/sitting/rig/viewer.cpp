#include "rig.h"

#include <QAbstractScrollArea>
#include <QApplication>
#include <QButtonGroup>
#include <QElapsedTimer>
#include <QLabel>
#include <QMouseEvent>
#include <QPainter>
#include <QPushButton>
#include <QScreen>
#include <QScrollArea>
#include <QScrollBar>
#include <QShortcut>
#include <QSignalBlocker>
#include <QSlider>
#include <QStyle>
#include <QStyleOptionSlider>
#include <QTextStream>
#include <QThread>
#include <QTimer>
#include <QVBoxLayout>
#include <exception>

namespace {
constexpr int duration = Rig::seconds * 1000;

const char viewerStyle[] = R"(
    QWidget { color: #e6eaef; font-size: 14px; }
    QWidget#viewer, QWidget#panel, QScrollArea { background: #191e27; }
    QWidget#player { background: #151a22; }
    QLabel#title { font-size: 26px; font-weight: 650; }
    QLabel#heading { font-size: 16px; font-weight: 600; }
    QLabel#secondary { color: #9daaba; font-size: 13px; }
    QLabel#value { color: #8ce2d2; font-size: 13px; }
    QLabel#time { font-family: monospace; font-size: 13px; }
    QFrame#rule { background: #303844; }
    QPushButton { background: #282f3a; border: 1px solid #343e4c; border-radius: 7px;
                  min-height: 32px; padding: 0 10px; }
    QPushButton:hover { background: #384453; }
    QPushButton:checked { background: #223f40; color: #98e9d8; border-color: #427973; }
    QPushButton#play { background: #8ce2d2; color: #112726; font-weight: 600; border: none; }
    QPushButton#play:hover { background: #aff1e5; }
    QPushButton#reset { color: #8ce2d2; background: transparent; padding: 0 3px;
                        font-size: 13px; border: 1px solid transparent; }
    QPushButton#reset:hover { color: white; }
    QPushButton:focus, QPushButton#reset:focus { border-color: #8ce2d2; }
    QSlider:horizontal { height: 22px; }
    QSlider::groove:horizontal { background: #394450; height: 4px; border-radius: 2px; }
    QSlider::sub-page:horizontal { background: #73cbbb; border-radius: 2px; }
    QSlider::handle:horizontal { background: #99e9da; width: 14px; border-radius: 7px; margin: -5px 0; }
    QSlider::handle:horizontal:hover, QSlider::handle:horizontal:focus { background: white; }
    QAbstractScrollArea::corner { background: #151a22; }
    QScrollBar { background: #151a22; border: none; }
    QScrollBar:vertical { width: 11px; }
    QScrollBar:horizontal { height: 11px; }
    QScrollBar::handle { background: #526170; min-height: 24px; min-width: 24px; border-radius: 5px; }
    QScrollBar::handle:hover { background: #739387; }
    QScrollBar::add-line, QScrollBar::sub-line { width: 0; height: 0; }
    QScrollBar::add-page, QScrollBar::sub-page { background: none; }
)";

class Canvas final : public QAbstractScrollArea {
    QImage frame;
    QPixmap squares{32, 32};
    bool native = false;
    bool checker = false;
    QPoint drag;

    QSize nativeSize() const {
        return QSize(Rig::width, Rig::height) / viewport()->devicePixelRatioF();
    }

    void updateRange() {
        const auto size = native ? nativeSize() : QSize(0, 0);
        auto set = [](QScrollBar *bar, int page, int length) {
            bar->setPageStep(page);
            bar->setRange(0, qMax(0, length - page));
        };
        set(horizontalScrollBar(), viewport()->width(), size.width());
        set(verticalScrollBar(), viewport()->height(), size.height());
    }

    void resizeEvent(QResizeEvent *) override { updateRange(); }
    void scrollContentsBy(int, int) override { viewport()->update(); }

    void paintEvent(QPaintEvent *) override {
        QPainter p(viewport());
        const QRect area = viewport()->rect();
        if (checker) p.drawTiledPixmap(area, squares);
        else p.fillRect(area, QColor("#10151d"));
        if (frame.isNull()) return;
        const QSize size = native ? nativeSize() : frame.size().scaled(area.size(), Qt::KeepAspectRatio);
        const int x = qMax(0, (area.width() - size.width()) / 2) - horizontalScrollBar()->value();
        const int y = qMax(0, (area.height() - size.height()) / 2) - verticalScrollBar()->value();
        p.setRenderHint(QPainter::SmoothPixmapTransform, !native);
        p.drawImage(QRect(QPoint(x, y), size), frame);
    }

    void mousePressEvent(QMouseEvent *e) override {
        if (!native || e->button() != Qt::LeftButton) return;
        drag = e->pos();
        viewport()->setCursor(Qt::ClosedHandCursor);
    }

    void mouseMoveEvent(QMouseEvent *e) override {
        if (!native || !(e->buttons() & Qt::LeftButton)) return;
        const QPoint delta = drag - e->pos();
        horizontalScrollBar()->setValue(horizontalScrollBar()->value() + delta.x());
        verticalScrollBar()->setValue(verticalScrollBar()->value() + delta.y());
        drag = e->pos();
    }

    void mouseReleaseEvent(QMouseEvent *) override {
        if (native) viewport()->setCursor(Qt::OpenHandCursor);
    }

public:
    Canvas() {
        setFrameShape(QFrame::NoFrame);
        squares.fill(QColor("#323b48"));
        QPainter p(&squares);
        p.fillRect(0, 0, 16, 16, QColor("#242c37"));
        p.fillRect(16, 16, 16, 16, QColor("#242c37"));
    }

    void setFrame(const QImage &image) { frame = image; viewport()->update(); }
    void setChecker(bool on) { checker = on; viewport()->update(); }

    void setNative(bool on) {
        native = on;
        viewport()->setCursor(on ? Qt::OpenHandCursor : Qt::ArrowCursor);
        updateRange();
        horizontalScrollBar()->setValue(horizontalScrollBar()->maximum() / 2);
        verticalScrollBar()->setValue(0);
        viewport()->update();
    }
};

// Щелчок по дорожке сразу переводит указатель в выбранную позицию.
class Slider final : public QSlider {
    void seek(QMouseEvent *event) {
        QStyleOptionSlider option;
        initStyleOption(&option);
        const int handle = style()->pixelMetric(QStyle::PM_SliderLength, &option, this);
        setValue(QStyle::sliderValueFromPosition(minimum(), maximum(),
                 event->pos().x() - handle / 2, width() - handle, option.upsideDown));
    }
    void mousePressEvent(QMouseEvent *e) override {
        if (e->button() == Qt::LeftButton) { setSliderDown(true); seek(e); }
    }
    void mouseMoveEvent(QMouseEvent *e) override { if (isSliderDown()) seek(e); }
    void mouseReleaseEvent(QMouseEvent *e) override {
        if (e->button() == Qt::LeftButton) setSliderDown(false);
    }
public:
    explicit Slider(const QString &name, int max = 100) : QSlider(Qt::Horizontal) {
        setAccessibleName(name);
        setCursor(Qt::PointingHandCursor);
        setFocusPolicy(Qt::TabFocus);
        setRange(0, max);
        setValue(max);
    }
};

QLabel *label(const QString &text, const char *role = "") {
    auto *l = new QLabel(text);
    l->setObjectName(role);
    return l;
}

QPushButton *button(const QString &name, const char *role = "") {
    auto *b = new QPushButton(name);
    b->setFocusPolicy(Qt::TabFocus);
    b->setCursor(Qt::PointingHandCursor);
    b->setObjectName(role);
    return b;
}

class Viewer final : public QWidget {
    Rig &rig;
    Controls controls;
    Canvas *canvas = new Canvas;
    QPushButton *play = button("Пауза", "play");
    Slider *timeline = new Slider("Время", duration);
    QLabel *time = label("", "time");
    QTimer timer;
    QElapsedTimer clock;
    int offset = 0;
    bool wire = false;
    QThread thread;
    QObject *worker = new QObject;
    bool busy = false, pending = false;
    unsigned revision = 0;

    // Один запрос в работе. Рендер может пропустить кадр, но не замедляет ход часов.
    void requestFrame() {
        if (busy) { pending = true; return; }
        busy = true;
        pending = false;
        const int ms = timer.isActive() ? int((offset + clock.elapsed()) % duration) : offset;
        QMetaObject::invokeMethod(worker, [this, ms, values = controls, mesh = wire, id = revision, source = rig] {
            QImage frame;
            try {
                frame = source.draw(ms / 1000., values, mesh);
            } catch (const std::exception &error) {
                const QString description = QString::fromUtf8(error.what());
                QMetaObject::invokeMethod(this, [description] {
                    QTextStream(stderr) << description << Qt::endl;
                    QApplication::exit(1);
                }, Qt::QueuedConnection);
                return;
            }
            QMetaObject::invokeMethod(this, [this, frame, ms, id] {
                busy = false;
                if (id == revision) {
                    canvas->setFrame(frame);
                    displayTime(ms);
                }
                if (pending) requestFrame();
            }, Qt::QueuedConnection);
        }, Qt::QueuedConnection);
    }

    void displayTime(int ms) {
        QSignalBlocker block(timeline);
        timeline->setValue(ms);
        time->setText(QString("%1 / %2 с").arg(QString::number(ms / 1000., 'f', 2).replace('.', ','))
                      .arg(Rig::seconds));
    }

    void pause() {
        timer.stop();
        ++revision;
        offset = timeline->value();
        play->setText("Пуск");
    }

    void toggle() {
        if (timer.isActive()) { pause(); requestFrame(); return; }
        play->setText("Пауза");
        clock.start();
        timer.start();
        requestFrame();
    }

    void seek(int ms) {
        pause();
        offset = ms;
        displayTime(ms);
        requestFrame();
    }

    QWidget *player() {
        auto *bar = new QWidget;
        bar->setObjectName("player");
        auto *row = new QHBoxLayout(bar);
        row->setContentsMargins(18, 14, 18, 14);
        row->setSpacing(15);
        play->setFixedWidth(86);
        play->setToolTip("Пробел");
        row->addWidget(play);
        row->addWidget(timeline, 1);
        row->addWidget(time);
        displayTime(0);
        connect(play, &QPushButton::clicked, this, &Viewer::toggle);
        connect(timeline, &QSlider::sliderPressed, this, &Viewer::pause);
        connect(timeline, &QSlider::valueChanged, this, &Viewer::seek);
        new QShortcut(Qt::Key_Space, this, [this] { toggle(); });
        for (int dir : {-1, 1}) {
            new QShortcut(dir < 0 ? Qt::Key_Left : Qt::Key_Right, this, [this, dir] {
                const int frames = Rig::seconds * Rig::fps;
                const int now = qRound(timeline->value() * Rig::fps / 1000.);
                seek(qRound(((now + dir + frames) % frames) * 1000. / Rig::fps));
            });
        }
        return bar;
    }

    QWidget *panel() {
        auto *box = new QWidget;
        box->setObjectName("panel");
        auto *column = new QVBoxLayout(box);
        column->setContentsMargins(23, 24, 23, 22);
        column->setSpacing(10);
        auto divider = [&] {
            auto *line = new QFrame;
            line->setObjectName("rule");
            line->setFixedHeight(1);
            column->addSpacing(7);
            column->addWidget(line);
            column->addSpacing(7);
        };
        column->addWidget(label("Naomi <span style='color:#8ce2d2'>MIST</span>", "title"));
        column->addWidget(label(QString("Sitting    ·    %1 × %2").arg(Rig::width).arg(Rig::height), "secondary"));
        divider();
        auto *header = new QHBoxLayout;
        auto *reset = button("Сбросить", "reset");
        reset->setToolTip("Вернуть все амплитуды к 100 %");
        header->addWidget(label("Амплитуды", "heading"));
        header->addStretch();
        header->addWidget(reset);
        column->addLayout(header);
        auto channel = [&](const QString &name, double Controls::*member) {
            auto *s = new Slider(name);
            auto *value = label("100 %", "value");
            auto *row = new QHBoxLayout;
            row->addWidget(label(name));
            row->addStretch();
            row->addWidget(value);
            auto *group = new QVBoxLayout;
            group->setSpacing(2);
            group->addLayout(row);
            group->addWidget(s);
            column->addLayout(group);
            connect(s, &QSlider::valueChanged, this, [this, member, value](int n) {
                controls.*member = n / 100.;
                value->setText(QString::number(n) + " %");
                requestFrame();
            });
            connect(reset, &QPushButton::clicked, s, [s] { s->setValue(100); });
        };
        channel("Дыхание", &Controls::breath);
        channel("Моргание", &Controls::blink);
        channel("Наклон головы", &Controls::head);
        channel("Волосы", &Controls::hair);
        channel("Ноги", &Controls::leg);
        divider();
        column->addWidget(label("Просмотр", "heading"));
        auto choice = [&](const char *left, const char *right, auto callback) {
            auto *row = new QHBoxLayout;
            auto *group = new QButtonGroup(box);
            for (auto *b : {button(left), button(right)}) {
                b->setCheckable(true);
                group->addButton(b);
                row->addWidget(b, 1);
            }
            group->buttons().first()->setChecked(true);
            connect(group->buttons().last(), &QAbstractButton::toggled, canvas, callback);
            column->addLayout(row);
        };
        choice("Вписать", "1:1", &Canvas::setNative);
        choice("Тёмный", "Шахматный", &Canvas::setChecker);
        auto *mesh = button("Сетка");
        mesh->setCheckable(true);
        connect(mesh, &QPushButton::toggled, this, [this](bool on) { wire = on; requestFrame(); });
        column->addWidget(mesh);
        column->addStretch();
        column->addWidget(label("Пробел    ·    Пуск и пауза", "secondary"));
        column->addWidget(label("←  →         ·    По кадрам", "secondary"));
        auto *scroll = new QScrollArea;
        scroll->setFrameShape(QFrame::NoFrame);
        scroll->setWidgetResizable(true);
        scroll->setWidget(box);
        scroll->setFixedWidth(288);
        return scroll;
    }

public:
    explicit Viewer(Rig &source) : rig(source) {
        setObjectName("viewer");
        setWindowTitle("Naomi MIST · Sitting");
        setStyleSheet(viewerStyle);
        auto *root = new QHBoxLayout(this);
        root->setContentsMargins(0, 0, 0, 0);
        root->setSpacing(0);
        auto *left = new QVBoxLayout;
        left->setSpacing(0);
        left->addWidget(canvas, 1);
        left->addWidget(player());
        root->addLayout(left, 1);
        root->addWidget(panel());
        setMinimumSize(680, 460);
        resize(QSize(900, 920).boundedTo(screen()->availableGeometry().size() - QSize(40, 70)));
        worker->moveToThread(&thread);
        connect(&thread, &QThread::finished, worker, &QObject::deleteLater);
        thread.start();
        timer.setTimerType(Qt::PreciseTimer);
        timer.setInterval(qRound(1000. / Rig::fps));
        connect(&timer, &QTimer::timeout, this, [this] { if (!isMinimized()) requestFrame(); });
        toggle();
    }

    ~Viewer() override {
        timer.stop();
        thread.quit();
        thread.wait();
    }
};
} // namespace

int showViewer(int argc, char **argv, Rig &rig) {
    QApplication app(argc, argv);
    Viewer viewer(rig);
    viewer.show();
    return app.exec();
}
