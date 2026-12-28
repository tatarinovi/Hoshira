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
    property string helper: Quickshell.env("HOME") + "/.local/lib/sorae/sorae-motion"

    readonly property bool requested: !!preferences.naomi_enabled
    readonly property string selected: preferences.naomi_output ?? ""
    property string initialOutput: ""
    readonly property string pinned: selected || initialOutput
    readonly property var output: Quickshell.screens.find(s => s.name === pinned) ?? null
    readonly property bool localFocus: perch.outputName === pinned
    readonly property int sw: output?.width ?? 0
    readonly property int sh: output?.height ?? 0
    readonly property LeanFigure actor: scene.item as LeanFigure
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
    // Temporary pose review. Keep the transparent area outside the figure
    // available to applications, including the gap between the feet.
    mask: Region {
        NaomiHit { figure: surface.actor; from: 0.76; a: 0.5; b: 0.53; top: 0.035; span: 0.34; tall: 0.16 }
        NaomiHit { figure: surface.actor; from: 0.74; a: 0.49; b: 0.48; top: 0.19; span: 0.44; tall: 0.20 }
        NaomiHit { figure: surface.actor; from: 0.61; a: 0.49; b: 0.47; top: 0.34; span: 0.43; tall: 0.16 }
        NaomiHit { figure: surface.actor; from: 0.45; a: 0.39; b: 0.37; top: 0.46; span: 0.19; tall: 0.22 }
        NaomiHit { figure: surface.actor; from: 0.56; a: 0.62; b: 0.55; top: 0.46; span: 0.19; tall: 0.22 }
        NaomiHit { figure: surface.actor; from: 0.35; a: 0.36; b: 0.42; top: 0.65; span: 0.14; tall: 0.23 }
        NaomiHit { figure: surface.actor; from: 0.31; a: 0.61; b: 0.54; top: 0.65; span: 0.14; tall: 0.23 }
        NaomiHit { figure: surface.actor; from: 0.16; a: 0.35; b: 0.45; top: 0.86; span: 0.15; tall: 0.13 }
        NaomiHit { figure: surface.actor; from: 0.32; a: 0.66; b: 0.55; top: 0.86; span: 0.14; tall: 0.12 }
    }
    implicitHeight: Math.max(1, Math.round(Math.min(sh * 0.8, sw * 0.9,
        Math.max(246, Math.min(sh * 0.29, 440)) * (preferences.naomi_scale ?? 100) / 100)))
    implicitWidth: Math.ceil(implicitHeight * 700 / 1568)

    NaomiPointer {
        id: pointer
        helper: surface.helper
        outputName: surface.pinned
        active: surface.visible && !!surface.actor?.followPointer && !!surface.actor?.looking
            && surface.actor.glanceEnd > 1.28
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
        sourceComponent: LeanFigure {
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
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: surface.actor?.nextPose()
    }
}
