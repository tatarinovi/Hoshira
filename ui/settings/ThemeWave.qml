pragma ComponentBehavior: Bound
import QtQuick
import "../design"
import "../design/Tone.js" as Tone

// Only freeze the settings item's own texture. No compositor capture and no
// permanent layer. The new palette is revealed once Core confirms the change.
Loader {
    id: wave
    required property Item contentSurface
    signal apply(var patch)
    active: false
    anchors.fill: contentSurface
    z: 1
    property point origin
    property var pending: null
    readonly property bool animated: visible && !!Window.window?.visible && contentSurface.visible
        && contentSurface.opacity === 1 && !Tokens.reducedMotion && Tokens.spatialDefault > 0
        && GraphicsInfo.api !== GraphicsInfo.Software && width > 0 && height > 0

    function dispatch(): void {
        if (!pending) return;
        const patch = pending;
        pending = null;
        apply(patch);
    }
    function cancel(): void {
        active = false;
        dispatch();
    }
    function change(control: Item, patch: var): void {
        cancel();
        const next = Object.assign({}, Tokens.prefs, patch);
        if (!animated || !control || Tone.isLight(next, Tokens.minuteOfDay, Tokens.wallpaperLuma) === Tokens.light) {
            apply(patch);
            return;
        }
        origin = control.mapToItem(wave, control.width / 2, control.height / 2);
        if (press.positionValid && control.contains(control.mapFromItem(contentSurface, press.lastPosition)))
            origin = press.lastPosition;
        pending = patch;
        active = true;
    }
    PointHandler {
        id: press
        property bool positionValid: false
        property point lastPosition
        onActiveChanged: {
            if (active) { lastPosition = point.position; positionValid = true; }
            else Qt.callLater(() => { if (!press.active) press.positionValid = false; });
        }
    }
    onAnimatedChanged: if (!animated && active) cancel()
    onWidthChanged: if (active) cancel()
    onHeightChanged: if (active) cancel()

    sourceComponent: ShaderEffect {
        id: reveal
        property point center: wave.origin
        property size extent: Qt.size(width, height)
        property real radius: -24
        property color accent: Tokens.accent
        property var previous: ShaderEffectSource {
            sourceItem: wave.contentSurface
            live: false
            onScheduledUpdateCompleted: {
                if (!wave.active || !wave.pending) return;
                deadline.interval = 600;
                deadline.restart();
                wave.dispatch();
            }
        }
        fragmentShader: Qt.resolvedUrl("theme-wave.frag.qsb")
        Component.onCompleted: previous.scheduleUpdate()
        // No stalled frame or failed IPC request may freeze the settings window.
        Timer { id: deadline; interval: 80; running: true; onTriggered: wave.cancel() }
        Connections {
            target: Tokens
            function onLightChanged(): void {
                if (!wave.active) return;
                if (wave.pending || sweep.running) {
                    wave.cancel();
                    return;
                }
                deadline.stop();
                sweep.start();
            }
        }
        NumberAnimation on radius {
            id: sweep
            running: false
            from: -24
            to: Math.hypot(Math.max(reveal.center.x, reveal.width - reveal.center.x),
                           Math.max(reveal.center.y, reveal.height - reveal.center.y)) + 24
            duration: Tokens.spatialDefault
            easing.type: Easing.InOutQuad
            onFinished: wave.active = false
        }
    }
}
