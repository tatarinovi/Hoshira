pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/desktop"
import "services/audio"

ShellRoot {
    Window {
        id: win
        width: 1080
        height: 400
        visible: true
        color: "#101a28"
        property int step: 0
        TestCase { id: test; when: false }
        Grid {
            id: grid
            columns: 3
            Repeater {
                id: tiles
                model: ["flame", "fall", "ring", "stars", "city", "rain"]
                Rectangle {
                    id: tile
                    required property string modelData
                    width: 360
                    height: 200
                    color: "#152131"
                    AudioVisualizer {
                        anchors.fill: parent
                        anchors.margins: 12
                        preview: win.step === 0
                        spec: ({visualizer_style: tile.modelData, gradient: true})
                        coverUrl: Qt.resolvedUrl("assets/dusk.png")
                    }
                }
            }
        }
        Timer {
            interval: 35
            running: win.step === 1
            repeat: true
            property int tick: 0
            onTriggered: {
                ++tick;
                const bands = [];
                for (let i = 0; i < 128; ++i)
                    bands.push(.34 + .23*Math.sin(i/9 + tick*.12) + .1*Math.sin(i*.5));
                AudioHistory.frame = {volume:.52,spectrum:bands,waveform:[]};
            }
        }
        Timer {
            id: shot
            running: true
            property real resting: 0
            interval: win.step === 1 ? 2400 : win.step === 2 ? 9000 : 650
            onTriggered: {
                const expected = win.step > 0 && win.step < 4 ? 6 : 0;
                if (AudioHistory.viewers !== expected) {
                    console.error("Unexpected subscriber count", AudioHistory.viewers, expected);
                    Qt.exit(1);
                    return;
                }
                if (win.step === 4) {
                    if (test.findChild(grid, "sceneSpectrum")) {
                        console.error("Hidden shader retained");
                        Qt.exit(1);
                        return;
                    }
                    console.log("RENDER_PASS");
                    Qt.quit();
                    return;
                }
                const waterfall = test.findChild(tiles.itemAt(1), "sceneSpectrum");
                if (!waterfall || waterfall.rows !== 48 || (win.step === 0 && waterfall.phase !== 0)
                        || (win.step === 1 && waterfall.phase <= 0)
                        || (win.step === 3 && waterfall.phase !== resting)) {
                    console.error("Unexpected waterfall state", win.step, waterfall?.rows, waterfall?.phase);
                    Qt.exit(1);
                    return;
                }
                if (win.step >= 2) {
                    resting = waterfall.phase;
                    if (++win.step === 4) grid.visible = false;
                    shot.start();
                    return;
                }
                grid.grabToImage(result => {
                    const shotName = win.step === 0 ? "preview" : "active";
                    if (!result.saveToFile(Quickshell.env("HOSHIRA_TEST_SHOTS") + "/scene-" + shotName + ".png")) {
                        Qt.exit(1);
                        return;
                    }
                    if (++win.step === 2) AudioHistory.frame = null;
                    shot.start();
                });
            }
        }
    }
}
