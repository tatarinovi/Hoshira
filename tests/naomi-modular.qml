pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "modules/naomi"

ShellRoot {
    Window {
        id: win
        visible: true
        flags: Qt.FramelessWindowHint
        width: 1260
        height: 1020
        readonly property string dir: Quickshell.env("SORAE_TEST_SHOTS")
        property int frame: 0
        readonly property var times: [0.63, 1.38, 3.57, 8.63, 0.63, 0.63, 0.63]
        Rectangle { anchors.fill: parent; color: "#252435" }
        Rectangle { x: 420; width: 420; height: parent.height; color: "#f1eef6" }
        component View: ModularFigure {
            height: 1020
            width: 420
            phase: win.times[win.frame]
            playing: false
        }
        View { id: first; upper: "top"; base: win.frame === 5 }
        View { x: 420; id: second; upper: win.frame === 4 ? "top" : "tank" }
        View { x: 840; id: third; base: true }
        Timer {
            id: clock
            interval: win.frame ? 60 : 600
            running: true
            onTriggered: {
                if (!first.ready || !second.ready || !third.ready || first.software ||
                    (win.frame === 1 && first.blink < 0.99)) {
                    console.error("Missing mesh or eyelids");
                    Qt.exit(1);
                    return;
                }
                win.contentItem.grabToImage(result => {
                    if (!result.saveToFile(win.dir + "/" + win.frame + ".png")) {
                        Qt.exit(1);
                        return;
                    }
                    if (win.frame + 1 === win.times.length) {
                        console.log("NAOMI_MODULAR_PASS");
                        Qt.quit();
                        return;
                    }
                    win.frame++;
                    clock.restart();
                });
            }
        }
    }
}
