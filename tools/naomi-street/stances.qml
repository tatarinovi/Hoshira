pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "layout"

// Script destinations on the actual scene clock without moving the pointer.
ShellRoot {
    id: root
    readonly property string capture: Quickshell.env("SORAE_STREET_CAPTURE") ?? ""
    readonly property bool video: Quickshell.env("SORAE_STREET_VIDEO") === "1"
    NaomiOverlay {
        id: surface
        preferences: ({naomi_enabled: true})
        animate: false
    }
    Timer {
        id: shot
        property int index: 0
        readonly property var stills: [0, 62.6, 65, 65.3, 65.6, 65.9, 66.2, 67.6, 77.6,
            137, 140, 140.5, 141.15, 142, 152.6, 215, 215.5, 216.1, 290, 290.55, 291.25, 300,
            305, 380, 380.55, 381.2, 455, 455.5, 456.1, 457, 457.65, 458.1, 458.55, 458.8, 459.5,
            530, 531.3, 532, 532.6, 533.2, 540, 540.4, 540.74, 541.1, 541.5]
        interval: index ? 5 : 350
        running: !!root.capture && index === 0
        onTriggered: {
            const figure = surface.actor;
            if (!figure?.ready) { shot.restart(); return; }
            if (!index) figure.automaticPoses = true;
            figure.grabToImage(result => {
                if (!root.video) console.log("STANCE", index, figure.pose, figure.changingPose, figure.headphonesProgress);
                if (!result.saveToFile(root.capture + "/" + index + ".png")) { Qt.exit(1); return; }
                if (++index === (root.video ? 1080 : stills.length)) {
                    console.log("STREET_CAPTURE_PASS"); Qt.quit(); return;
                }
                if (root.video) {
                    if (index >= 300 && index <= 900 && index % 120 === 60)
                        figure.gait.startStep([1, 2, 0, 2, 1, 0][(index - 300) / 120], index / 60);
                    figure.phase = index / 60;
                } else {
                    // Start music while leaning, stop with hands behind back and
                    // start again from the pockets. No real player is involved.
                    if ([2, 15, 23, 35].includes(index)) figure.gait.startStep(1, stills[index]);
                    if ([10, 26, 40].includes(index)) figure.gait.startStep(2, stills[index]);
                    if (index === 18) figure.gait.startStep(0, stills[index]);
                    if (index === 22 || index === 37) surface.listening = true;
                    if (index === 29) surface.listening = false;
                    figure.phase = stills[index];
                }
                shot.restart();
            });
        }
    }
}
