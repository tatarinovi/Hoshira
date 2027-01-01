import QtQuick
import QtWebEngine

Item {
    id: stage
    property alias payload: surface.payload
    readonly property alias rendered: surface.rendered
    property rect figure
    // Держим центр и масштаб неизменными, включая смену компактной
    // поверхности на широкую для лежачей позы. Вне слоя ввод прозрачен.
    clip: true
    WebEngineView {
        x: stage.figure.x + Math.round((stage.figure.width - width)/2)
        // Keep Chromium rendering while the shell waits for the first model frame.
        property real reveal: 0
        opacity: rendered ? reveal : 0
        y: stage.figure.y + (1 - reveal) * stage.figure.height
        width: Math.ceil(stage.figure.height * 1.14)
        height: stage.figure.height
        id: surface
        property string payload: ""
        property bool rendered: false
        backgroundColor: "transparent"
        settings.localContentCanAccessFileUrls: false
        settings.localContentCanAccessRemoteUrls: false
        settings.javascriptCanOpenWindows: false
        settings.webGLEnabled: true
        profile: WebEngineProfile { offTheRecord: true }
        url: Qt.resolvedUrl("desktop.html")
        onRenderProcessTerminated: Qt.quit()
        onLoadingChanged: info => {
            if (info.status === WebEngineView.LoadFailedStatus) Qt.quit();
        }
        function sync(): void {
            if (rendered && payload) runJavaScript("window.naomiUpdate(" + payload + ")");
        }
        onPayloadChanged: {
            if (payload && reveal < 1) reveal = JSON.parse(payload).reveal ?? 1;
            sync();
        }
        Timer {
            running: surface.payload !== ""
            interval: surface.rendered ? 2000 : 100
            repeat: true
            onTriggered: surface.runJavaScript("window.naomiReady === true", ok => {
                if (!surface) return;
                if (surface.rendered && !ok) Qt.quit();
                if (ok && !surface.rendered) {
                    surface.rendered = true;
                    surface.sync();
                }
            })
        }
    }
}
