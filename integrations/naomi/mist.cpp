#include "interaction.h"
#include <QCoreApplication>
#include <QPainter>
#include <QPointer>
#include <QQmlExtensionPlugin>
#include <QQuickPaintedItem>
#include <QQuickWindow>
#include <QThreadPool>
#include <algorithm>
#include <array>
#include <cmath>
#include <memory>

namespace {
constexpr int floorY = 1834;
constexpr int count = Rig::seconds * Rig::fps;

struct Frame {
    QImage pixels;
    QPointF crown;
    QRectF rect;
};

struct Request {
    Controls controls;
    int index = 0;
    QSize size;
    bool animate = true;
};

// Один объект на видимый экземпляр Mist. Загрузка и растеризация идут
// последовательно вне потока интерфейса. Одновременно выполняется один кадр.
struct Renderer {
    QString path;
    std::unique_ptr<Rig> rig;
    std::array<Frame, count> cache;
    QSize cachedSize;
    bool worn = false;

    Frame render(const Request &r) {
        if (!rig)
            rig = std::make_unique<Rig>(path);
        const auto &c = r.controls;
        const bool idle = r.animate && c.reaction == 0 && c.lean == 0 && c.follow == 0 &&
                          (c.headphones == 0 || c.headphones == 1);
        // В покое обрезаем пустые края. Кеш всегда ограничен одним
        // размером и одной позой аксессуара. На больших экранах его нет.
        const int pad = idle ? r.size.width() / 5 : 0;
        const int w = r.size.width() - 2 * pad;
        const bool reuse = idle && qint64(w) * r.size.height() * 4 * count <= 48 * 1024 * 1024;
        if (cachedSize != r.size || (idle && worn != (c.headphones == 1))) {
            for (auto &frame : cache)
                frame = {};
            cachedSize = r.size;
            worn = c.headphones == 1;
        }
        auto &slot = cache.at(r.index);
        if (reuse && !slot.pixels.isNull())
            return slot;
        const double time = double(r.index) / Rig::fps;
        QImage full = rig->draw(time, c);
        // Масштабируем предумноженный цвет вместе с альфой, без обрезки
        // поднятых локтей. Базовая линия сандалий лежит на краю окна.
        QImage canvas(full.constBits(), Rig::width, floorY, full.bytesPerLine(), full.format());
        auto small = canvas.scaled(r.size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        Frame result{pad ? small.copy(pad, 0, w, small.height()) : small, rig->crown(time, c),
                     QRectF(double(pad) / r.size.width(), 0, double(w) / r.size.width(), 1)};
        if (reuse)
            slot = result;
        return result;
    }
};

class MistCanvas : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    Q_PROPERTY(bool failed READ failed NOTIFY readyChanged)
    Q_PROPERTY(QPointF crown READ crown NOTIFY crownChanged)
    Q_PROPERTY(double affection READ affection NOTIFY affectionChanged)
    std::shared_ptr<Renderer> renderer = std::make_shared<Renderer>();
    Interaction interaction;
    Frame frame;
    Request next;
    bool busy = false, pending = false, broken = false;
    double intensity = 0;

    void start() {
        busy = true;
        pending = false;
        QThreadPool::globalInstance()->start(
            [model = renderer, self = QPointer<MistCanvas>(this), request = next] {
                Frame pixels;
                QString error;
                try {
                    pixels = model->render(request);
                } catch (const std::exception &e) {
                    error = QString::fromUtf8(e.what());
                }
                // При скрытии или смене модели не удерживаем окно и не
                // доставляем старый результат новому экземпляру.
                QMetaObject::invokeMethod(
                    QCoreApplication::instance(),
                    [self, pixels, error] {
                        if (!self)
                            return;
                        self->busy = false;
                        if (!error.isEmpty()) {
                            self->broken = true;
                            qWarning().noquote() << "Naomi Mist —" << error;
                            emit self->readyChanged();
                            return;
                        }
                        bool first = !self->ready();
                        bool moved = self->frame.crown != pixels.crown;
                        self->frame = pixels;
                        self->update();
                        if (moved)
                            emit self->crownChanged();
                        if (self && first)
                            emit self->readyChanged();
                        if (self && self->pending)
                            self->start();
                    },
                    Qt::QueuedConnection);
            });
    }

public:
    bool ready() const { return !frame.pixels.isNull(); }
    bool failed() const { return broken; }
    double affection() const { return intensity; }
    QPointF crown() const { return ready() ? frame.crown : QPointF(514, 170); }

    Q_INVOKABLE void load(const QUrl &path) {
        if (renderer->path.isEmpty())
            renderer->path = path.toLocalFile();
    }
    Q_INVOKABLE void pointAt(qreal x, qreal y) {
        if (ready())
            interaction.move(QPointF(x, y) - crown());
    }
    Q_INVOKABLE void leave() { interaction.leave(); }

    Q_INVOKABLE void present(double phase, double dt, bool animate, double headphones) {
        if (broken || renderer->path.isEmpty() || width() < 1 || height() < 1)
            return;
        auto dpr = window() ? window()->effectiveDevicePixelRatio() : 1.;
        next.size = {std::clamp(qRound(width() * dpr), 1, Rig::width),
                     std::clamp(qRound(height() * dpr), 1, floorY)};
        next.index = animate ? int(std::fmod(std::max(0., phase), Rig::seconds) * Rig::fps) : 0;
        next.animate = animate;
        auto &c = next.controls;
        if (animate) {
            c = {};
            interaction.update(dt);
            interaction.apply(c);
        } else {
            interaction = {};
            c = {0, 0, 0, 0, 0, 0, 0, 0};
        }
        c.headphones = std::clamp(headphones, 0., 1.);
        if (intensity != c.reaction) {
            intensity = c.reaction;
            emit affectionChanged();
        }
        if (busy)
            pending = true;
        else
            start();
    }

    void paint(QPainter *p) override {
        if (!ready())
            return;
        p->setRenderHint(QPainter::SmoothPixmapTransform);
        const QRectF target(frame.rect.x() * width(), 0, frame.rect.width() * width(), height());
        p->drawImage(target, frame.pixels);
    }

signals:
    void readyChanged();
    void crownChanged();
    void affectionChanged();
};
} // namespace

class MistPlugin final : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override { qmlRegisterType<MistCanvas>(uri, 1, 0, "MistCanvas"); }
};

#include "mist.moc"
