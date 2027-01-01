import QtQuick
import QtWebEngine

Item {
    id: stage
    property alias payload: surface.payload
    readonly property alias rendered: surface.rendered
    property rect figure
    WebEngineView {
        x: stage.figure.x
        y: stage.figure.y
        width: stage.figure.width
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
        onPayloadChanged: sync()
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
