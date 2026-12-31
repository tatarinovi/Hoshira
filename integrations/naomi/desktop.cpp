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
        if (!view.isVisible()) {
            view.setScreen(screen);
            layer->setScreen(screen);
        } else if (view.screen() != screen) return app.exit(6);
        view.resize(w, h);
        layer->setMargins({state["x"].toInt(), state["y"].toInt(), 0, 0});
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
