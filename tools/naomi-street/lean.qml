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
    NaomiPerch { id: perch; enabled: true }

    PanelWindow { // qmllint disable uncreatable-type
        id: surface
        readonly property var output: perch.display ?? Quickshell.screens[0] ?? null
        readonly property int sw: output?.width ?? 0
        readonly property int sh: output?.height ?? 0
        readonly property int gap: Math.min(70, Math.round(sh * 0.055))
        screen: output
        visible: root.shown && !!output && !perch.fullscreen && !perch.overview
        color: "transparent"
        anchors { bottom: true; right: true }
        // qmllint disable missing-property
        margins.bottom: gap
        // qmllint enable missing-property
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "sorae-street-lean"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        implicitHeight: Math.round(Math.min(sh * 0.52, sw * 0.72, Math.max(246, Math.min(sh * 0.29, 440))))
        implicitWidth: Math.ceil(implicitHeight * 700 / 1568)

        function aim(r: rect): point {
            const eyeX = sw - implicitHeight * 0.107;
            const eyeY = sh - gap - implicitHeight * 0.872;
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
                direction: surface.aim(perch.windowRect)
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
