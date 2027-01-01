// Adapted from Trendorin/yami 4.0.1 shell/src/viz.rs (LICENSES/Yami-MIT.txt).
pragma ComponentBehavior: Bound
import QtQuick
import "../island"
import "../../design"

ShaderEffect {
    id: scene
    objectName: "sceneSpectrum"
    required property real activity
    required property int mode
    required property var levels
    required property var ramp
    required property string coverUrl
    required property bool preview

    fragmentShader: Qt.resolvedUrl("scene-spectrum.frag.qsb")
    property real look: mode
    property vector2d res: Qt.vector2d(width, height)
    property color low: Qt.darker(ramp[0], 1.8)
    property color mid: ramp[3]
    property color high: Qt.tint(ramp[7], Qt.alpha("white", 0.38))
    property color backdrop: Tokens.tint
    property real phase: 0
    property real energy: 0
    property real rows: samples.height
    property real head: samples.row
    property real albumAspect: art.ready ? art.implicitWidth / Math.max(1, art.implicitHeight) : 0
    property var album: AlbumArt {
        id: art
        visible: false
        requestedSource: scene.mode === 2 ? scene.coverUrl : ""
    }
    // Only one 64-pixel row is written per Motion update, even at 4K.
    // Waterfall keeps a ring of 48 rows, all other effects need only one.
    property var spectrum: Canvas {
        id: samples
        width: 64
        height: scene.mode === 1 ? 48 : 1
        visible: false
        property int row: -1
        property real last: 0
        property bool reset: true
        onAvailableChanged: if (available) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            const values = scene.levels;
            if (reset) {
                ctx.clearRect(0, 0, width, height);
                row = -1;
                last = 0;
                reset = false;
            }
            if (!values?.length) return;
            const now = Date.now();
            const dt = last ? Math.min(.05, (now - last) / 1000) : 0;
            last = now;
            row = (row + 1) % height;
            ctx.clearRect(0, row, width, 1);
            ctx.fillStyle = "#ffffff";
            let peak = 0;
            for (let i = 0; i < width; ++i) {
                const level = Math.max(0, Math.min(1, values[Math.floor(i * values.length / width)]));
                peak = Math.max(peak, level);
                ctx.globalAlpha = level;
                ctx.fillRect(i, row, 1, 1);
            }
            ctx.globalAlpha = 1;
            scene.energy = peak;
            if (!scene.preview) scene.phase += dt * (.6 + peak);
        }
    }
    onLevelsChanged: if (samples) samples.requestPaint()
    onModeChanged: if (samples) { samples.reset = true; samples.requestPaint(); }
    onPreviewChanged: if (samples) { samples.reset = true; samples.requestPaint(); }
    property real thumbnail: preview ? 1 : 0
}
