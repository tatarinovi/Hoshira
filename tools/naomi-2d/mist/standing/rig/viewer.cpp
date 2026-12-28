#include "interaction.h"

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
#include <initializer_list>

namespace {
constexpr int duration = Rig::seconds * 1000;
constexpr int figureHeight = 1747; // Высота силуэта Standing в исходной позе.
constexpr int desktopHeight = 313;
constexpr qint64 headphonesDuration = 3200;
enum class Zoom { Fit, Native, Desktop };
enum class Background { Dark, Light, Checker };
template<class T> struct Option { T value; const char *name; const char *tip; };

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
                  min-height: 32px; padding: 0 6px; }
    QPushButton:hover { background: #384453; }
    QPushButton:checked { background: #223f40; color: #98e9d8; border-color: #427973; }
    QPushButton#play { background: #8ce2d2; color: #112726; font-weight: 600; border: none; }
    QPushButton#play:hover { background: #aff1e5; }
    QPushButton#reset { color: #8ce2d2; background: transparent; padding: 0 3px;
                        font-size: 13px; border: 1px solid transparent; }
    QPushButton#reset:hover { color: white; }
    QPushButton:focus, QPushButton#reset:focus { border-color: #8ce2d2; }
    QSlider:horizontal { height: 18px; }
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
    QRect frameRect;
    QPointF crown, pointer{-1, -1};
    Interaction interaction;
    QPixmap squares{32, 32};
    Zoom zoom = Zoom::Fit;
    Background background = Background::Dark;
    QPoint drag;

    void leaveCrown() {
        pointer = {-1, -1};
        interaction.leave();
    }

    void updateRange() {
        leaveCrown();
        const auto size = zoom == Zoom::Native ?
            QSize(Rig::width, Rig::height) / viewport()->devicePixelRatioF() : QSize(0, 0);
        auto set = [](QScrollBar *bar, int page, int length) {
            bar->setPageStep(page);
            bar->setRange(0, qMax(0, length - page));
        };
        set(horizontalScrollBar(), viewport()->width(), size.width());
        set(verticalScrollBar(), viewport()->height(), size.height());
    }

    bool event(QEvent *e) override {
        const bool handled = QAbstractScrollArea::event(e);
        if (e->type() == QEvent::DevicePixelRatioChange) updateRange();
        return handled;
    }

    bool viewportEvent(QEvent *e) override {
        if (e->type() == QEvent::Leave) leaveCrown();
        return QAbstractScrollArea::viewportEvent(e);
    }

    void resizeEvent(QResizeEvent *) override { updateRange(); }
    void scrollContentsBy(int, int) override { leaveCrown(); viewport()->update(); }

    void paintEvent(QPaintEvent *) override {
        QPainter p(viewport());
        const QRect area = viewport()->rect();
        if (background == Background::Checker) p.drawTiledPixmap(area, squares);
        else p.fillRect(area, QColor(background == Background::Light ? "#f4f3ef" : "#10151d"));
        if (frame.isNull()) return;
        // 1:1 и высоту на рабочем столе измеряем в пикселях экрана, независимо от DPI.
        const auto ratio = viewport()->devicePixelRatioF();
        const QSize pixels = area.size() * ratio;
        p.scale(1 / ratio, 1 / ratio);
        QSize size = frame.size();
        if (zoom == Zoom::Fit) size.scale(pixels, Qt::KeepAspectRatio);
        if (zoom == Zoom::Desktop) size *= double(desktopHeight) / figureHeight;
        const int x = qMax(0, (pixels.width() - size.width()) / 2) - qRound(horizontalScrollBar()->value() * ratio);
        const int y = qMax(0, (pixels.height() - size.height()) / 2) - qRound(verticalScrollBar()->value() * ratio);
        frameRect = QRect(QPoint(x, y), size);
        if (size == frame.size()) p.drawImage(x, y, frame);
        else p.drawImage(x, y, frame.scaled(size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation));
    }

    void mousePressEvent(QMouseEvent *e) override {
        if (zoom != Zoom::Native || e->button() != Qt::LeftButton) return;
        leaveCrown();
        drag = e->pos();
        viewport()->setCursor(Qt::ClosedHandCursor);
    }

    void mouseMoveEvent(QMouseEvent *e) override {
        if (zoom == Zoom::Native && (e->buttons() & Qt::LeftButton)) {
            const QPoint delta = drag - e->pos();
            horizontalScrollBar()->setValue(horizontalScrollBar()->value() + delta.x());
            verticalScrollBar()->setValue(verticalScrollBar()->value() + delta.y());
            drag = e->pos();
            return;
        }
        // Сама анимация головы под неподвижной мышью не создаёт поглаживаний.
        if (frameRect.isEmpty() || pointer == e->position()) return;
        pointer = e->position();
        const auto p = pointer * viewport()->devicePixelRatioF() - frameRect.topLeft();
        const QPointF local = QPointF(p.x() * Rig::width / frameRect.width(),
                                      p.y() * Rig::height / frameRect.height()) - crown;
        interaction.move(local);
        const bool openHand = zoom == Zoom::Native || Interaction::contains(local);
        viewport()->setCursor(openHand ? Qt::OpenHandCursor : Qt::ArrowCursor);
    }

    void mouseReleaseEvent(QMouseEvent *) override {
        if (zoom == Zoom::Native) viewport()->setCursor(Qt::OpenHandCursor);
    }

public:
    Canvas() {
        setFrameShape(QFrame::NoFrame);
        viewport()->setMouseTracking(true);
        squares.fill(QColor("#323b48"));
        QPainter p(&squares);
        p.fillRect(0, 0, 16, 16, QColor("#242c37"));
        p.fillRect(16, 16, 16, 16, QColor("#242c37"));
    }

    void setFrame(const QImage &image, QPointF center) {
        frame = image;
        crown = center;
        viewport()->update();
    }

    void advance(double dt, Controls &controls) {
        interaction.update(dt);
        interaction.apply(controls);
    }

    void setPhase(double level) { interaction.preview(level); }
    void setBackground(Background mode) { background = mode; viewport()->update(); }

    void setZoom(Zoom mode) {
        if (mode == zoom) return;
        zoom = mode;
        viewport()->setCursor(mode == Zoom::Native ? Qt::OpenHandCursor : Qt::ArrowCursor);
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
    QLabel *intensity = label("0 %", "value");
    QTimer timer;
    QElapsedTimer clock, effects;
    qint64 lastTick = 0, headphoneOffset = 0, headphoneChanged = 0;
    int offset = 0;
    bool playing = false, wire = false, wearing = false;
    QThread thread;
    QObject *worker = new QObject;
    bool busy = false, pending = false;
    unsigned revision = 0;

    qint64 headphonesAt(qint64 now) const {
        const qint64 delta = now - headphoneChanged;
        return std::clamp<qint64>(headphoneOffset + (wearing ? delta : -delta), 0, headphonesDuration);
    }

    // Скраббер управляет циклом позы. У мыши и наушников собственное время.
    void tick() {
        const auto now = effects.elapsed();
        const Controls before = controls;
        canvas->advance((now - lastTick) / 1000., controls);
        lastTick = now;
        controls.headphones = double(headphonesAt(now)) / headphonesDuration;
        const bool changed = controls.reaction != before.reaction || controls.lean != before.lean ||
                             controls.follow != before.follow || controls.headphones != before.headphones;
        if (changed || (playing && !isMinimized())) requestFrame();
    }

    // Один запрос в работе. Рендер может пропустить кадр, но не замедляет ход часов.
    void requestFrame() {
        if (busy) { pending = true; return; }
        busy = true;
        pending = false;
        const int ms = playing ? int((offset + clock.elapsed()) % duration) : offset;
        QMetaObject::invokeMethod(worker, [this, ms, values = controls, mesh = wire, id = revision, source = rig] {
            QImage frame;
            QPointF center;
            try {
                frame = source.draw(ms / 1000., values, mesh);
                center = source.crown(ms / 1000., values);
            } catch (const std::exception &error) {
                const QString description = QString::fromUtf8(error.what());
                QMetaObject::invokeMethod(this, [description] {
                    QTextStream(stderr) << description << Qt::endl;
                    QApplication::exit(1);
                }, Qt::QueuedConnection);
                return;
            }
            QMetaObject::invokeMethod(this, [this, frame, center, ms, id, amount = qRound(values.reaction * 100)] {
                busy = false;
                if (id == revision) {
                    canvas->setFrame(frame, center);
                    intensity->setText(QString::number(amount) + " %");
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
        playing = false;
        ++revision;
        offset = timeline->value();
        play->setText("Пуск");
    }

    void toggle() {
        if (playing) { pause(); requestFrame(); return; }
        play->setText("Пауза");
        clock.start();
        playing = true;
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
        play->setToolTip("Пробел · Пауза движения. Поглаживание и наушники остаются активны");
        row->addWidget(play);
        row->addWidget(timeline, 1);
        row->addWidget(time);
        displayTime(0);
        connect(play, &QPushButton::clicked, this, &Viewer::toggle);
        connect(timeline, &QSlider::sliderPressed, this, [this] {
            if (playing) toggle();
        });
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
        column->setContentsMargins(22, 18, 22, 16);
        column->setSpacing(6);
        auto divider = [&] {
            auto *line = new QFrame;
            line->setObjectName("rule");
            line->setFixedHeight(1);
            column->addSpacing(4);
            column->addWidget(line);
            column->addSpacing(4);
        };
        auto choice = [&]<class T>(void (Canvas::*apply)(T), std::initializer_list<Option<T>> options) {
            auto *row = new QHBoxLayout;
            row->setSpacing(6);
            auto *group = new QButtonGroup(box);
            for (const auto &option : options) {
                auto *b = button(option.name);
                b->setCheckable(true);
                b->setToolTip(option.tip);
                group->addButton(b);
                row->addWidget(b, 1);
                connect(b, &QPushButton::clicked, canvas, [this, apply, option] {
                    (canvas->*apply)(option.value);
                });
            }
            group->buttons().first()->setChecked(true);
            column->addLayout(row);
        };
        column->addWidget(label("Naomi <span style='color:#8ce2d2'>MIST</span>", "title"));
        column->addWidget(label(QString("Standing    ·    %1 × %2").arg(Rig::width).arg(Rig::height), "secondary"));
        divider();
        auto *stroke = new QHBoxLayout;
        stroke->addWidget(label("Поглаживание", "heading"));
        stroke->addStretch();
        stroke->addWidget(intensity);
        column->addLayout(stroke);
        column->addWidget(label("«Авто» — гладьте макушку без клика.", "secondary"));
        choice(&Canvas::setPhase, {
            {-1., "Авто", "Реакция на движение курсора"},
            {0., "1", "Спокойное выражение"},
            {.35, "2", "Улыбка и лёгкий прищур"},
            {.70, "3", "Выраженный румянец"},
            {1., "4", "Закрытые глаза и довольная улыбка"}
        });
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
            group->setSpacing(0);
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
        channel("Перенос веса", &Controls::weight);
        channel("Руки", &Controls::arms);
        channel("Наклон головы", &Controls::head);
        channel("Моргание", &Controls::blink);
        channel("Пряди волос", &Controls::hair);
        channel("Коса", &Controls::braid);
        channel("Юбка", &Controls::skirt);
        divider();
        auto *view = new QHBoxLayout;
        auto *headphones = button("Наушники");
        headphones->setCheckable(true);
        headphones->setToolTip("H · Надеть или снять наушники");
        connect(headphones, &QPushButton::toggled, this, [this](bool on) {
            const auto now = effects.elapsed();
            headphoneOffset = headphonesAt(now);
            headphoneChanged = now;
            wearing = on;
        });
        auto *shortcut = new QShortcut(Qt::Key_H, this, [headphones] { headphones->click(); });
        shortcut->setAutoRepeat(false);
        auto *mesh = button("Сетка");
        mesh->setCheckable(true);
        mesh->setToolTip("Показать сетку деформации и точки привязки");
        connect(mesh, &QPushButton::toggled, this, [this](bool on) { wire = on; requestFrame(); });
        view->addWidget(label("Просмотр", "heading"));
        view->addStretch();
        view->addWidget(headphones);
        view->addWidget(mesh);
        column->addLayout(view);
        choice(&Canvas::setZoom, {
            {Zoom::Fit, "Вписать", "Показать весь холст"},
            {Zoom::Native, "1:1", "Исходный размер. Перетаскивайте холст мышью"},
            {Zoom::Desktop, "313 px", "Масштаб рабочего стола. Высота фигуры 313 пикселей"}
        });
        choice(&Canvas::setBackground, {
            {Background::Dark, "Тёмный", "Тёмный фон"},
            {Background::Light, "Светлый", "Светлый фон"},
            {Background::Checker, "Шахматка", "Проверить прозрачность краёв на шахматном фоне"}
        });
        column->addStretch();
        column->addWidget(label("Пробел · Пауза  ← → · Кадр  H · Наушники", "secondary"));
        auto *scroll = new QScrollArea;
        scroll->setFrameShape(QFrame::NoFrame);
        scroll->setWidgetResizable(true);
        scroll->setWidget(box);
        scroll->setFixedWidth(324);
        return scroll;
    }

public:
    explicit Viewer(Rig &source) : rig(source) {
        setObjectName("viewer");
        setWindowTitle("Naomi MIST · Standing");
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
        setMinimumSize(690, 460);
        resize(QSize(880, 850).boundedTo(screen()->availableGeometry().size() - QSize(40, 60)));
        worker->moveToThread(&thread);
        connect(&thread, &QThread::finished, worker, &QObject::deleteLater);
        thread.start();
        timer.setTimerType(Qt::PreciseTimer);
        timer.setInterval(qRound(1000. / Rig::fps));
        connect(&timer, &QTimer::timeout, this, &Viewer::tick);
        effects.start();
        timer.start();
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
