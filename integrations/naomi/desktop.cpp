// Отдельный процесс нужен QtWebEngine для инициализации до создания приложения.
// Единственный канал с оболочкой — строки JSON в stdin, без сокетов и портов.
#include <LayerShellQt/Window>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickView>
#include <QSocketNotifier>
#include <QTimer>
#include <QtWebEngineQuick>
#include <unistd.h>

using Layer = LayerShellQt::Window;

int main(int argc, char **argv) {
    QtWebEngineQuick::initialize();
    QGuiApplication app(argc, argv);
    if (app.platformName() != "wayland") return 2;
    QQuickView view;
    view.setColor(Qt::transparent);
    view.setFlags(Qt::FramelessWindowHint | Qt::WindowTransparentForInput | Qt::WindowDoesNotAcceptFocus);
    view.setResizeMode(QQuickView::SizeRootObjectToView);
    const auto url = QUrl::fromLocalFile(app.applicationDirPath() + "/desktop.qml");
    view.setSource(url);
    auto *root = view.rootObject();
    if (!root) return 3;
    auto *layer = Layer::get(&view);
    layer->setScope("hoshira-naomi-3d");
    layer->setAnchors(Layer::Anchors(Layer::AnchorLeft) | Layer::AnchorTop);
    layer->setLayer(Layer::LayerTop);
    layer->setKeyboardInteractivity(Layer::KeyboardInteractivityNone);
    layer->setExclusiveZone(-1);
    QByteArray pending;
    QSocketNotifier input(STDIN_FILENO, QSocketNotifier::Read);
    QObject::connect(&input, &QSocketNotifier::activated, [&] {
        char buf[8192];
        const auto size = read(STDIN_FILENO, buf, sizeof buf);
        if (size <= 0) return app.quit();
        pending.append(buf, size);
        if (pending.size() > 65536) return app.exit(4);
        const auto end = pending.lastIndexOf('\n');
        if (end < 0) return;
        const auto line = pending.first(end).split('\n').last();
        pending.remove(0, end + 1);
        const auto state = QJsonDocument::fromJson(line).object();
        QScreen *screen = nullptr;
        for (auto *candidate : app.screens())
            if (candidate->name() == state["output"].toString()) screen = candidate;
        const int w = state["width"].toInt(), h = state["height"].toInt();
        if (!screen || w <= 0 || h <= 0 || w > 8192 || h > 8192) return app.exit(5);
        // Выход layer-shell назначается при создании поверхности. Сохраняем
        // дерево Quick и WebEngine, меняем только нативное окно.
        if (view.isVisible() && layer->screen() != screen) {
            view.hide();
            view.destroy();
        }
        if (!view.isVisible()) {
            view.setScreen(screen);
            layer->setScreen(screen);
        }
        // Umbriel пересогласует все слои при каждом изменении отступов.
        // На время переноса двигаем лишь содержимое. WebGL сохраняет
        // исходный размер буфера, а в покое слой снова компактный.
        const bool stage = state["stage"].toBool();
        const QPoint position(state["x"].toInt(), state["y"].toInt());
        const QPoint origin = stage ? QPoint() : position;
        const QSize layerSize = stage ? screen->size() : QSize(w, h);
        const QMargins margins(origin.x(), origin.y(), 0, 0);
        if (view.size() != layerSize) view.resize(layerSize);
        if (layer->margins() != margins) layer->setMargins(margins);
        root->setProperty("figure", QRectF(position - origin, QSize(w, h)));
        root->setProperty("payload", QString::fromUtf8(QJsonDocument(state["frame"].toObject()).toJson(QJsonDocument::Compact)));
        if (!view.isVisible()) view.show();
    });
    QTimer poll;
    bool ready = false;
    QObject::connect(&poll, &QTimer::timeout, [&] {
        if (!root->property("rendered").toBool()) return;
        if (!ready) {
            ready = true;
            puts("ready");
            fflush(stdout);
            poll.stop();
        }
    });
    poll.start(60);
    QTimer::singleShot(18000, [&] { if (!ready) app.exit(7); });
    return app.exec();
}
