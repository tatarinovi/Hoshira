// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
import QtQuick
import "../../design"
import "../../services/island"
import "FoxSprite.js" as Sprite
import "FoxFrames.js" as Frames

// Pixel-art kitsune drawn in code (FoxSprite.js): lies, stands or walks. Independent
// controller channels (breath, tail, head, pointer parallax, rest/walk/stride)
// drive it; colours come from tokens only.
Item {
    id: root
    required property var media
    property bool active: true
    property bool fullscreen: false
    property bool lookActive: false
    property point lookPosition: Qt.point(0, 0)
    // Copper fur stays fixed across themes; the tail tip follows the resolved accent.
    readonly property color bodyInk: Tokens.fox.body
    readonly property color lightInk: Tokens.fox.light
    readonly property color shadeInk: Tokens.fox.shade
    readonly property color darkInk: Tokens.fox.dark
    readonly property color eyeInk: Tokens.fox.eye
    readonly property color tailTipInk: Tokens.accent
    property var runs: []
    function rebuild() {
        const next = Frames.frame(behavior.pose);
        const previous = runs;
        if (next === previous || (next.length === previous.length && next.every((v, i) => previous[i] === v)))
            return;
        runs = next;
        drawing.requestPaint();
        if (fullscreen) guard.expectFrame();
    }
    implicitWidth: 52
    implicitHeight: 30
    FrameGuard {
        id: guard
        window: root.Window.window
        enabled: root.fullscreen && root.visible && root.active
        onStalledChanged: {
            behavior.lastTick = Date.now();
            behavior.pendingBeat = 0;
        }
    }
    FoxController {
        id: behavior
        automatic: !guard.stalled
        cpu: root.media.cpu
        active: root.active && root.visible
        reducedMotion: Tokens.reducedMotion
        playing: root.media.playing
        audioAvailable: root.media.monitoring
        energy: root.media.energy
        hovered: pointer.hovered
        pointerX: Math.max(-1, Math.min(1, pointer.point.position.x / root.width * 2 - 1))
        pointerY: Math.max(-1, Math.min(1, pointer.point.position.y / root.height * 2 - 1))
        looking: root.lookActive && (Tokens.prefs.fox_tracking ?? true)
        lookX: root.lookPosition.x - root.width / 2
        lookY: root.lookPosition.y - root.height / 2
        onPoseChanged: root.rebuild()
    }
    Connections {
        target: root.media
        function onBeat(strength) {
            if (root.active && root.visible && !guard.stalled && !Tokens.reducedMotion)
                behavior.beat(strength);
        }
    }
    HoverHandler {
        id: pointer
    }
    onBodyInkChanged: drawing.requestPaint()
    onLightInkChanged: drawing.requestPaint()
    onDarkInkChanged: drawing.requestPaint()
    onShadeInkChanged: drawing.requestPaint()
    onEyeInkChanged: drawing.requestPaint()
    onTailTipInkChanged: drawing.requestPaint()
    // Cells are painted as whole 1x1 squares (runs per row) with no smoothing, so the
    // sprite stays crisp at 1x and at integer scales.
    Canvas {
        id: drawing
        anchors.fill: parent
        antialiasing: false
        smooth: false
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const scale = Math.min(width / Sprite.W, height / Sprite.H);
            ctx.translate((width - Sprite.W * scale) / 2, (height - Sprite.H * scale) / 2);
            ctx.scale(scale, scale);
            const colors = [null, root.bodyInk, root.lightInk, root.darkInk, root.shadeInk, root.bodyInk, root.tailTipInk, root.eyeInk];
            const runs = root.runs;
            for (let i = 0; i < runs.length; i += 4) {
                ctx.fillStyle = colors[runs[i]];
                ctx.fillRect(runs[i+1], runs[i+2], runs[i+3], 1);
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: {
            root.rebuild();
            requestPaint();
        }
    }
}
