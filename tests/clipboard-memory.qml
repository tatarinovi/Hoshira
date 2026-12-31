import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "services"
import "modules"

ShellRoot {
    id: fixture
    property int remaining: 0
    property int completed: 0
    property int created: 0
    property int released: 0
    property bool loaded: false

    ClipboardService {
        id: clips
        link: QtObject { property var preferences: ({clipboard_history: true}) }
        executable: Quickshell.env("HOSHIRA_TEST_BIN")
    }
    IpcHandler {
        target: "loop"
        function rows(): int { return clips.ready ? clips.rows.length : -1; }
        function newest(): int { return clips.rows[0]?.id ?? -1; }
        function run(n: int): void { fixture.remaining = n; }
        function clear(): void { clips.send({op: "clear"}); }
        function state(): string {
            return [fixture.completed, fixture.created, fixture.released, loader.active, !!loader.item].join(":");
        }
    }

    FloatingWindow {
        visible: true
        implicitWidth: 920
        implicitHeight: 540
        color: "#222938"
        Loader {
            id: loader
            active: false
            x: 16; y: 30; width: 374; height: 382
            sourceComponent: ClipboardPanel {
                clipboard: clips
                sideSpace: 440
                shown: true
                Component.onCompleted: fixture.created++
                Component.onDestruction: fixture.released++
            }
        }
        TestCase { id: test; when: false }
        Timer {
            running: fixture.remaining > 0
            repeat: true
            interval: 30
            onTriggered: {
                if (!loader.active) {
                    loader.active = true;
                    return;
                }
                const panel = loader.item;
                const list = test.findChild(panel, "historyList");
                if (!list || list.count < 6) return;
                for (let i = 0; i < 6; i++) {
                    const item = list.itemAtIndex(i);
                    if (!item?.picture || test.findChild(item, "thumb")?.status !== Image.Ready) return;
                }
                // Skip the hover delay. Exercise each enlarged image in turn.
                if (!panel.enlarged) {
                    panel.enlarged = list.itemAtIndex(fixture.completed % 6).picture;
                    return;
                }
                const image = test.findChild(panel, "clipboardImagePreview");
                if (!image.visible || image.status !== Image.Ready || image.paintedWidth < 100) return;
                if (!fixture.loaded) {
                    fixture.loaded = true;
                    return;
                }
                fixture.loaded = false;
                loader.active = false;
                fixture.completed++;
                fixture.remaining--;
            }
        }
    }
}
