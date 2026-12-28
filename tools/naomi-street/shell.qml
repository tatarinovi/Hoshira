pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "Strip.js" as Strip

ShellRoot {
    id: root
    property bool shown: true
    readonly property string capture: Quickshell.env("SORAE_STREET_CAPTURE") ?? ""
    readonly property bool video: Quickshell.env("SORAE_STREET_VIDEO") === "1"
    readonly property bool ready: !!view && view.ready
    readonly property Comparison view: scene.item as Comparison
    property int ticks: 0

    Window {
        id: window
        title: "Naomi · Street"
        visible: root.shown
        width: 960; height: 800
        onClosing: Qt.quit()
        Shortcut { sequence: "Escape"; onActivated: Qt.quit() }
        Loader {
            id: scene
            anchors.fill: parent
            active: window.visible && window.visibility !== Window.Minimized
            sourceComponent: Comparison {
                onPhaseChanged: ++root.ticks
                NumberAnimation on phase {
                    from: 0; to: Strip.frames
                    loops: Animation.Infinite
                    duration: Strip.period
                    running: root.ready && !root.capture
                }
            }
        }
    }

    IpcHandler {
        target: "street"
        function hide(): void { root.shown = false; }
        function reveal(): void { root.shown = true; }
        function status(): string {
            return JSON.stringify({loaded: !!root.view, ready:root.ready, ticks:root.ticks});
        }
        function close(): void { Qt.quit(); }
    }

    // An explicit time step keeps the exported A/B comparison independent of
    // the renderer's speed. The last still samples the exact loop boundary.
    Timer {
        id: shot
        property int index: 0
        readonly property var stills: [0,0.4,1,31,31.6,32,59.8,60]
        interval: index ? 5 : 200
        running: !!root.capture && root.ready && index === 0
        onTriggered: {
            root.view.grabToImage(result => {
                if (!result.saveToFile(root.capture + "/" + index + ".png")) { Qt.exit(1); return; }
                if (++index === (root.video ? 300 : stills.length)) {
                    console.log("STREET_CAPTURE_PASS"); Qt.quit(); return;
                }
                root.view.phase = root.video ? index * Strip.frames / 300 : stills[index];
                shot.restart();
            });
        }
    }
}
