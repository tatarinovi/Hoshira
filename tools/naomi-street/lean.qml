pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root
    property bool shown: true
    readonly property LeanFigure actor: scene.item as LeanFigure
    readonly property string capture: Quickshell.env("SORAE_STREET_CAPTURE") ?? ""
    readonly property bool video: Quickshell.env("SORAE_STREET_VIDEO") === "1"
    property int ticks: 0
    property string pinned: Quickshell.env("SORAE_STREET_OUTPUT") || ""
    NaomiPerch {
        id: perch
        enabled: true
        onOutputNameChanged: if (!root.pinned && outputName) root.pinned = outputName
    }
    Timer {
        // Allow the initial Niri snapshot to choose the display when available.
        running: !root.pinned && Quickshell.screens.length > 0
        interval: 500
        onTriggered: root.pinned = Quickshell.screens[0].name
    }

    PanelWindow { // qmllint disable uncreatable-type
        id: surface
        readonly property var output: Quickshell.screens.find(s => s.name === root.pinned) ?? null
        readonly property bool localFocus: perch.outputName === root.pinned
        readonly property int sw: output?.width ?? 0
        readonly property int sh: output?.height ?? 0
        screen: output
        visible: root.shown && !!output && !(localFocus && perch.fullscreen) && !perch.overview
        color: "transparent"
        anchors { bottom: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "sorae-street-lean"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        implicitHeight: Math.round(Math.min(sh * 0.52, sw * 0.72, Math.max(246, Math.min(sh * 0.29, 440))))
        implicitWidth: Math.ceil(implicitHeight * 700 / 1568)

        function aim(r: rect): point {
            const eyeX = sw - implicitHeight * 0.107;
            const eyeY = sh - implicitHeight * 0.869;
            const dx = (r.width ? r.x + r.width / 2 : sw * 0.43) - eyeX;
            const dy = (r.height ? r.y + r.height / 2 : sh * 0.47) - eyeY;
            const distance = Math.max(implicitHeight * 0.25, Math.hypot(dx, dy), 1);
            return Qt.point(dx / distance, dy / distance);
        }
        Loader {
            id: scene
            anchors.fill: parent
            active: surface.visible
            sourceComponent: LeanFigure {
                direction: surface.aim(surface.localFocus ? perch.windowRect : Qt.rect(0, 0, 0, 0))
                Behavior on direction { PropertyAnimation { duration: 280; easing.type: Easing.InOutCubic } }
                onPhaseChanged: ++root.ticks
                NumberAnimation on phase {
                    running: !!root.actor && root.actor.ready && !root.capture
                    loops: Animation.Infinite
                    from: 0; to: 10; duration: 10000
                }
            }
        }
    }

    IpcHandler {
        target: "street"
        function hide(): void { root.shown = false; }
        function reveal(): void { root.shown = true; }
        function close(): void { Qt.quit(); }
        function status(): string {
            return JSON.stringify({loaded: !!root.actor, ready: !!root.actor?.ready, ticks: root.ticks,
                output: surface.output?.name, focused: surface.localFocus,
                dx: root.actor?.direction.x, dy: root.actor?.direction.y});
        }
    }

    Timer {
        id: shot
        property int index: 0
        readonly property var stills: [0, 1.42, 2.6, 4, 5, 7.13, 10]
        interval: index ? 5 : 350
        running: !!root.capture && !!root.actor?.ready && index === 0
        onTriggered: root.actor.grabToImage(result => {
            if (!result.saveToFile(root.capture + "/" + index + ".png")) { Qt.exit(1); return; }
            if (++index === (root.video ? 600 : stills.length)) {
                console.log("STREET_CAPTURE_PASS"); Qt.quit(); return;
            }
            root.actor.phase = root.video ? index / 60 : stills[index];
            shot.restart();
        })
    }
}
