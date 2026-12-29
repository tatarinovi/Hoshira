pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../modules/naomi"
import "../services"

PanelWindow { // qmllint disable uncreatable-type
    id: surface
    required property var preferences
    property bool paused: false
    property bool animate: true
    readonly property bool requested: !!preferences.naomi_enabled
    readonly property string selected: preferences.naomi_output ?? ""
    property string initialOutput: ""
    readonly property string pinned: selected || initialOutput
    readonly property var output: Quickshell.screens.find(s => s.name === pinned) ?? null
    readonly property int sw: output?.width ?? 0
    readonly property int sh: output?.height ?? 0
    readonly property ModularFigure actor: scene.item as ModularFigure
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
    WlrLayershell.namespace: "sorae-naomi"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    implicitHeight: Math.max(1, Math.round(Math.min(sh * 0.8, sw * 0.9,
        Math.max(246, Math.min(sh * 0.29, 440)) * (preferences.naomi_scale ?? 100) / 100)))
    implicitWidth: Math.ceil(implicitHeight * 420 / 1020)

    NaomiPointer {
        id: pointer
        outputName: surface.output?.name ?? ""
        active: surface.visible && surface.animate && !!surface.actor?.ready && !surface.actor.software
    }
    Loader {
        id: scene
        anchors.fill: parent
        active: surface.visible
        sourceComponent: ModularFigure {
            // The helper reports output-local buffer pixels. The actual window
            // ratio can be fractional even when wl_output.scale is an integer.
            readonly property real ratio: Window.window?.devicePixelRatio || Screen.devicePixelRatio
            cursor: pointer.present ? Qt.point(pointer.position.x / ratio - (surface.sw - width),
                pointer.position.y / ratio - (surface.sh - height)) : Qt.point(-1, -1)
            cursorHere: pointer.present && cursor.x >= 0 && cursor.x < width && cursor.y >= 0 && cursor.y < height
            playing: surface.animate
            base: surface.preferences.naomi_base ?? false
            upper: surface.preferences.naomi_upper ?? "top"
        }
    }
}
