pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import "../modules/naomi"
import "../services"

PanelWindow { // qmllint disable uncreatable-type
    id: surface
    required property var preferences
    property bool paused: false
    property bool animate: true
    property bool musicPlaying: false
    property bool listening: false
    onMusicPlayingChanged: {
        if (musicPlaying) {
            releaseHeadphones.stop();
            listening = true;
        } else releaseHeadphones.restart();
    }
    Timer {
        id: releaseHeadphones
        interval: 1800
        onTriggered: surface.listening = false
    }
    property string helper: Quickshell.env("SORAE_MOTION_HELPER")
        || Quickshell.env("HOME") + "/.local/lib/sorae/sorae-motion"

    readonly property bool requested: !!preferences.naomi_enabled
    readonly property string selected: preferences.naomi_output ?? ""
    property string initialOutput: ""
    readonly property string pinned: selected || initialOutput
    readonly property var output: Quickshell.screens.find(s => s.name === pinned) ?? null
    readonly property bool localFocus: perch.outputName === pinned
    readonly property int sw: output?.width ?? 0
    readonly property int sh: output?.height ?? 0
    readonly property bool useMist: preferences.naomi_model === "mist"
    readonly property LeanFigure actor: scene.item as LeanFigure
    readonly property MistFigure mist: scene.item as MistFigure
    readonly property bool tracking: pointer.tracking
    function pin(): void {
        if (!requested || selected) initialOutput = "";
        else if (!initialOutput && perch.outputName) initialOutput = perch.outputName;
    }
    onSelectedChanged: Qt.callLater(pin)
    onRequestedChanged: Qt.callLater(pin)
    NaomiPerch {
        id: perch
        enabled: surface.requested
        pinned: surface.pinned
        onOutputNameChanged: surface.pin()
    }
    Timer {
        // Without Niri the first display is pinned just once.
        running: surface.requested && !surface.pinned && Quickshell.screens.length > 0
        interval: 500
        onTriggered: surface.initialOutput = Quickshell.screens[0].name
    }
    screen: output
    visible: requested && !!output && !paused && !perch.overview
        && !(perch.fullscreen && (preferences.naomi_hide_fullscreen ?? true))
    color: "transparent"
    anchors { bottom: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "sorae-street-lean"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Указатель проходит во все окна под обеими моделями.
    mask: Region {}
    readonly property int figureHeight: Math.max(1, Math.round(Math.min(sh * 0.8, sw * 0.9,
        Math.max(246, Math.min(sh * 0.29, 440)) * (preferences.naomi_scale ?? 100) / 100)))
    implicitHeight: useMist ? Math.round(figureHeight * 1834 / 1747) : figureHeight
    implicitWidth: useMist ? Math.round(figureHeight * 1024 / 1747) : Math.ceil(figureHeight * 700 / 1568)

    function stroke(px: real, py: real): void {
        if (!mist?.ready || !animate) return;
        const x = px - (sw - implicitWidth);
        const y = py - (sh - implicitHeight);
        if (x >= 0 && x < implicitWidth && y >= 0 && y < implicitHeight * 0.2)
            mist.pointAt(x, y);
        else mist.leave();
    }
    NaomiPointer {
        id: pointer
        helper: surface.helper
        outputName: surface.pinned
        active: surface.visible && surface.animate && (surface.useMist ? !!surface.mist?.ready
            : !!surface.actor?.followPointer && !!surface.actor?.looking && surface.actor.glanceEnd > 1.28)
        onPositionChanged: {
            if (surface.useMist) {
                const scale = surface.Screen.devicePixelRatio;
                surface.stroke(position.x / scale, position.y / scale);
            }
        }
        onTrackingChanged: if (!tracking) surface.mist?.leave()
    }
    function aim(r: rect, scale: real): point {
        const x = pointer.tracking ? pointer.position.x / scale : r.width ? r.x + r.width / 2 : sw * 0.43;
        const y = pointer.tracking ? pointer.position.y / scale : r.height ? r.y + r.height / 2 : sh * 0.47;
        const dx = x - (sw - implicitHeight * (832 - (actor?.jawX ?? 667)) / 1568);
        const dy = y - (sh - implicitHeight * (1530 - (actor?.jawY ?? 249) + 82) / 1568);
        const distance = Math.max(implicitHeight * 0.22, Math.hypot(dx, dy), 1);
        return Qt.point(dx / distance, dy / distance);
    }
    Loader {
        id: scene
        anchors.fill: parent
        active: surface.visible
        sourceComponent: surface.useMist ? mistScene : pulseScene
    }
    Component {
        id: mistScene
        MistFigure {
            animate: surface.animate
            musicPlaying: surface.listening
        }
    }
    Component {
        id: pulseScene
        LeanFigure {
            id: figure
            musicPlaying: surface.listening
            animateHeadphones: surface.animate
            automaticPoses: surface.animate
            followPointer: surface.animate && (surface.preferences.naomi_tracking ?? true)
            pointerHere: pointer.tracking
            interval: surface.preferences.naomi_glance_seconds ?? 15
            direction: surface.aim(perch.windowRect, Screen.devicePixelRatio)
            Behavior on direction {
                enabled: surface.animate
                PropertyAnimation { duration: 105; easing.type: Easing.OutQuad }
            }
            Behavior on headDirection {
                enabled: surface.animate
                PropertyAnimation { duration: 290; easing.type: Easing.OutQuad }
            }
            FrameAnimation {
                running: surface.animate && figure.ready
                onTriggered: figure.phase += Math.min(frameTime, 0.1)
            }
        }
    }
}
