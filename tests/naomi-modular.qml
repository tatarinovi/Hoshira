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
        height: 1044
        readonly property string dir: Quickshell.env("HOSHIRA_TEST_SHOTS")
        property int frame: 0
        property bool showEars: true
        readonly property var times: [0.63, 1.38, 3.57, 8.63, 0.63, 0.63, 0.63, 0.63, 0.63, 0.63, 0.63, 0.63]
        Rectangle { anchors.fill: parent; color: "#252435" }
        Rectangle { x: 420; width: 420; height: parent.height; color: "#f1eef6" }
        component View: ModularFigure {
            height: 1044
            width: 420
            phase: win.times[win.frame]
            ears: win.showEars
            playing: false
        }
        View { id: first; upper: "top"; base: win.frame === 5; outfit: win.frame === 9 || win.frame === 10 ? "iris" : "cargo" }
        View { x: 420; id: second; upper: win.frame === 4 ? "top" : "tank" }
        View { x: 840; id: third; base: true }
        Timer {
            id: clock
            interval: win.frame || !win.showEars ? 60 : 600
            running: true
            onTriggered: {
                if (!first.ready || !second.ready || !third.ready || first.software ||
                    (win.frame === 1 && first.blink < 0.99)) {
                    console.error("Missing mesh or eyelids");
                    Qt.exit(1);
                    return;
                }
                win.contentItem.grabToImage(result => {
                    const prefix = win.showEars ? "" : "no-ears-";
                    if (!result.saveToFile(win.dir + "/" + prefix + win.frame + ".png")) {
                        Qt.exit(1);
                        return;
                    }
                    // Compare the same three live figures at rest and mid-stroke.
                    if (win.showEars && [0, 8, 9].includes(win.frame)) {
                        win.showEars = false;
                        clock.restart();
                        return;
                    }
                    win.showEars = true;
                    if (win.frame + 1 === win.times.length) {
                        console.log("NAOMI_MODULAR_PASS");
                        Qt.quit();
                        return;
                    }
                    if (win.frame === 6 || win.frame === 7) {
                        const begin = win.frame === 6 ? 0 : 71;
                        const end = win.frame === 6 ? 71 : 114;
                        for (const view of [first, second, third]) {
                            for (let f = begin; f < end; ++f) {
                                view.stroke.sample(291 + 36 * Math.cos(f / 3), 78 + 9 * Math.sin(f / 3));
                                view.stroke.advance(1 / 30);
                            }
                            if ((win.frame === 6 && view.stroke.shy < .5) ||
                                (win.frame === 7 && view.stroke.hug < .95)) {
                                console.error("Incomplete gesture", view.stroke.shy, view.stroke.hug);
                                Qt.exit(1); return;
                            }
                        }
                    }
                    if (win.frame === 9)
                        for (const view of [first, second, third]) {
                            view.stroke.leave();
                            for (let f = 0; f < 120; ++f) view.stroke.advance(1 / 30);
                        }
                    win.frame++;
                    clock.restart();
                });
            }
        }
    }
}
