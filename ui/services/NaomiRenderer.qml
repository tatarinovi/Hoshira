pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Каждая видимая поверхность владеет своим процессом. При смене экрана
// старый процесс перестаёт участвовать в выборе модели.
Scope {
    id: renderer
    required property string outputName
    property bool stage: false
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
                    width: rect.width, height: rect.height, stage: renderer.stage, frame: renderer.frame}) + "\n");
            }
        }
    }
    // Позиция и состояние приходят в одной итерации. Не добавляем
    // второй кадровый таймер к уже готовой координате захвата.
    function flush(): void { refresh.stop(); worker?.send(); }
    onBoundsChanged: if (outputName) Qt.callLater(flush)
    onStageChanged: if (outputName) Qt.callLater(flush)
    // Наведение и взгляд могут приходить с частотой опроса мыши.
    onFrameChanged: if (outputName && !refresh.running) refresh.start()
    Timer { id: refresh; interval: 16; onTriggered: renderer.flush() }
}
