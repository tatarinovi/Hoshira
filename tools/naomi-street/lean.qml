pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "layout"

ShellRoot {
    id: root
    readonly property string capture: Quickshell.env("SORAE_STREET_CAPTURE") ?? ""
    readonly property bool video: Quickshell.env("SORAE_STREET_VIDEO") === "1"
    property int ticks: 0
    property bool shown: true
    NaomiOverlay {
        id: surface
        preferences: ({naomi_enabled: true, naomi_output: Quickshell.env("SORAE_STREET_OUTPUT") || ""})
        paused: !root.shown
        animate: !root.capture
        helper: decodeURIComponent(Qt.resolvedUrl("motion/sorae-motion").toString().slice(7))
    }
    Connections {
        target: surface.actor
        function onPhaseChanged(): void { ++root.ticks; }
    }
    IpcHandler {
        target: "street"
        function hide(): void { root.shown = false; }
        function reveal(): void { root.shown = true; }
        function close(): void { Qt.quit(); }
        function status(): string {
            return JSON.stringify({loaded: !!surface.actor, ready: !!surface.actor?.ready, ticks: root.ticks,
                output: surface.output?.name, focused: surface.localFocus, tracking: surface.tracking,
                looking: !!surface.actor?.looking, turn: surface.actor?.turn, gaze: surface.actor?.gaze,
                skipped: surface.actor?.glanceEnd === 0, dx: surface.actor?.direction.x, dy: surface.actor?.direction.y});
        }
    }
    Timer {
        id: shot
        property int index: 0
        readonly property var stills: [0, 1.42, 2.6, 4, 5, 7.13, 30]
        interval: index ? 5 : 350
        running: !!root.capture && !!surface.actor?.ready && index === 0
        onTriggered: surface.actor.grabToImage(result => {
            if (!result.saveToFile(root.capture + "/" + index + ".png")) { Qt.exit(1); return; }
            if (++index === (root.video ? 900 : stills.length)) {
                console.log("STREET_CAPTURE_PASS"); Qt.quit(); return;
            }
            surface.actor.phase = root.video ? index / 60 : stills[index];
            shot.restart();
        })
    }
}
