pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "modules/naomi"

ShellRoot {
    Window {
        id: win
        visible: true
        flags: Qt.FramelessWindowHint
        width: 1440
        height: 1080
        readonly property string dir: Quickshell.env("HOSHIRA_TEST_SHOTS")
        readonly property bool video: Quickshell.env("HOSHIRA_NAOMI_ACTIONS_VIDEO") === "1"
        readonly property var stills: [0, 11, 13, 15, 17, 21, 39, 66, 95, 120, 144, 173, 190, 204, 207, 209, 211, 213, 217, 220, 223, 225, 227, 229, 232, 235, 238, 240, 254, 266, 288, 305, 310, 315, 322, 331, 341, 358, 390]
        property int frame: 0
        Rectangle { anchors.fill: parent; color: "#262135" }
        Rectangle { x: 720; width: 720; height: 1080; color: "#eae5f0" }
        component View: ModularFigure {
            width: 420; height: 1044; y: 18
            playing: false
            still: false
            phase: .63
        }
        View { id: first; x: 150; upper: "top" }
        View { id: second; x: 870; outfit: "iris" }
        function tick(): void {
            const f = ++frame;
            for (const figure of [first, second]) {
                figure.held = f >= 9 && f < 71;
                figure.swing = f >= 20 && f < 74 ? Math.sin((f - 20) * Math.PI / 27) * .95 : 0;
                figure.turn = f >= 98 && f < 188 ? Math.sin((f - 98) * Math.PI / 45) : 0;
                figure.headphones = f >= 190;
                figure.listening = f >= 202 && f < 302;
                figure.cursorHere = f > 240 && f < 295;
                if (figure.cursorHere)
                    figure.cursor = Qt.point(178 + 35 * Math.cos(f / 3), 72 + 10 * Math.sin(f / 3));
                figure.advance(1 / 30);
            }
        }
        Timer {
            id: clock
            interval: win.frame ? 20 : 500
            running: true
            onTriggered: {
                if (!first.ready || !second.ready || first.software) {
                    Qt.exit(1); return;
                }
                win.contentItem.grabToImage(result => {
                    const id = ("00" + win.frame).slice(-3);
                    if (!result.saveToFile(win.dir + "/action-" + id + ".png")) {
                        Qt.exit(1); return;
                    }
                    if (win.frame === 390) {
                        console.log("NAOMI_ACTIONS_PASS");
                        Qt.quit(); return;
                    }
                    do { win.tick(); } while (!win.video && !win.stills.includes(win.frame));
                    clock.restart();
                });
            }
        }
    }
}
