pragma ComponentBehavior: Bound
import QtQuick
import "../../services"

Item {
    id: figure
    required property bool animate
    required property bool musicPlaying
    property real phase: 0
    property real headphonesProgress: 0
    readonly property var canvas: scene.item
    readonly property bool ready: !!canvas?.ready && !canvas?.failed
    readonly property real affection: canvas?.affection ?? 0
    readonly property point head: Qt.point((canvas?.crown.x ?? 514) * width / 1024,
                                           (canvas?.crown.y ?? 170) * height / 1834)
    function pointAt(px: real, py: real): void {
        if (animate && ready && width && height)
            canvas.pointAt(px * 1024 / width, py * 1834 / height);
    }
    function leave(): void { canvas?.leave(); }

    // Плеер задаёт цель, а не новый клип. Если он возобновился во время
    // снятия, продолжаем с текущего положения рук и дужки.
    function advance(dt: real): void {
        if (!canvas || canvas.failed) return;
        if (animate) {
            phase += dt;
            headphonesProgress = Math.max(0, Math.min(1,
                headphonesProgress + (musicPlaying ? dt : -dt) / 3.2));
        } else headphonesProgress = musicPlaying ? 1 : 0;
        canvas.present(phase, dt, animate, headphonesProgress);
    }
    function refresh(): void { advance(0); }
    onAnimateChanged: Qt.callLater(refresh)
    onMusicPlayingChanged: if (!animate) Qt.callLater(refresh)
    onWidthChanged: Qt.callLater(refresh)
    onHeightChanged: Qt.callLater(refresh)
    FrameAnimation {
        id: clock
        property real elapsed: 0
        property real previous: 0
        running: figure.animate && figure.ready
        onRunningChanged: { elapsed = 0; previous = 0; }
        onTriggered: {
            elapsed += Math.min(frameTime, 0.1);
            // На 75 и 144 Гц сохраняем остаток интервала между обновлениями.
            if (Math.floor(elapsed * 30) === Math.floor(previous * 30)) return;
            figure.advance(elapsed - previous);
            previous = elapsed;
        }
    }

    // Пока распаковываются текстуры, сохраняем модель в исходной позе.
    Image {
        visible: !figure.ready
        width: parent.width
        height: parent.height * 1920 / 1834
        source: visible ? "../../assets/naomi/mist/standing.png" : ""
        fillMode: Image.Stretch
        smooth: true
    }
    NaomiMistSource { id: modulePath }
    Loader {
        id: scene
        anchors.fill: parent
        source: modulePath.componentUrl
        onLoaded: Qt.callLater(figure.refresh)
    }
}
