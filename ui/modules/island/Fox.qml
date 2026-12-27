// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Sorae on 2026-12-27. See LICENSES/Nayori.md.
import QtQuick
import "../../design"
import "../../services/island"
import "FoxSprite.js" as Sprite

// Pixel-art kitsune drawn in code (FoxSprite.js): lies, stands or walks. Independent
// controller channels (breath, tail, head, pointer parallax, rest/walk/stride)
// drive it; colours come from tokens only.
Item {
    id: root
    required property var media
    property bool active: true
    property bool lookActive: false
    property point lookPosition: Qt.point(0, 0)
    // Copper fur stays fixed across themes; the tail tip follows the resolved accent.
    readonly property color bodyInk: Tokens.fox.body
    readonly property color lightInk: Tokens.fox.light
    readonly property color shadeInk: Tokens.fox.shade
    readonly property color darkInk: Tokens.fox.dark
    readonly property color eyeInk: Tokens.fox.eye
    readonly property color tailTipInk: Tokens.accent
    property var cells: []
    // Only the torso moves once the resting pose has settled. Cache the
    // palette indices, not the colours, at 1/20 pixel breath increments.
    readonly property var breaths: []
    function frame(pose: var): var {
        if (pose.rest !== 1 || Math.abs(pose.x) + Math.abs(pose.y) + Math.abs(pose.tail) + Math.abs(pose.head) > 0.001)
            return Sprite.render(pose);
        const index = Math.round(pose.breath * 20);
        if (!breaths[index])
            breaths[index] = Sprite.render({ rest: 1, breath: index / 20 });
        return breaths[index];
    }
    function rebuild() {
        const next = frame(behavior.pose);
        if (next === cells)
            return;
        let same = cells.length === next.length;
        for (let i = 0; same && i < next.length; i++)
            if (cells[i] !== next[i])
                same = false;
        if (same)
            return;
        cells = next;
        drawing.requestPaint();
    }
    implicitWidth: 52
    implicitHeight: 30
    FoxController {
        id: behavior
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
            if (root.active && root.visible && !Tokens.reducedMotion)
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
            const cells = root.cells;
            for (let y = 0; y < Sprite.H; y++) {
                let x = 0;
                while (x < Sprite.W) {
                    const id = cells[y * Sprite.W + x];
                    let end = x + 1;
                    while (end < Sprite.W && cells[y * Sprite.W + end] === id)
                        end++;
                    if (id) {
                        ctx.fillStyle = colors[id];
                        ctx.fillRect(x, y, end - x, 1);
                    }
                    x = end;
                }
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
