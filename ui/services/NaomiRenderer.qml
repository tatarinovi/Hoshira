pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Каждая видимая поверхность владеет своим процессом. При смене экрана
// старый процесс перестаёт участвовать в выборе модели.
Scope {
    id: renderer
    required property string outputName
    required property rect bounds
    required property var frame
    readonly property var worker: workers.instances[0] ?? null
    readonly property bool ready: !!worker?.ready && worker.modelData === outputName && !!outputName
    readonly property string helper: decodeURIComponent(Qt.resolvedUrl("../assets/naomi/hoshira-naomi-3d").toString().slice(7))

    Variants {
        id: workers
        model: renderer.outputName ? [renderer.outputName] : []
        Process {
            id: process
            required property string modelData
            property bool ready: false
            property bool startedOk: false
            command: ["sh", "-c", 'test -x "$1" && exec "$1"', "naomi", renderer.helper]
            running: true
            stdinEnabled: true
            onStarted: {
                startedOk = true;
                send();
            }
            onExited: {
                ready = false;
                startedOk = false;
            }
            stdout: SplitParser {
                onRead: line => { if (line === "ready") process.ready = true; }
            }
            function send(): void {
                const rect = renderer.bounds;
                if (!startedOk || !running || modelData !== renderer.outputName) return;
                write(JSON.stringify({output: modelData, x: rect.x, y: rect.y,
                    width: rect.width, height: rect.height, frame: renderer.frame}) + "\n");
            }
        }
    }
    // Объединяем поток координат и изменения состояния за один кадр.
    onFrameChanged: if (outputName && !flush.running) flush.start()
    onBoundsChanged: if (outputName && !flush.running) flush.start()
    Timer {
        id: flush
        interval: 16
        onTriggered: renderer.worker?.send()
    }
}
