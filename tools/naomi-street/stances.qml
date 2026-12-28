pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "layout"

// Advance the actual scene clock past the random waits without moving the pointer.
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
            305, 380, 380.55, 381.2, 455, 455.5, 456.1, 457, 457.5, 458.1, 458.2, 458.8, 459.5,
            530, 531.3, 532, 532.6, 533.2]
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
                // Skip 60s (a whole number of breathing, blink and glance cycles).
                if (root.video) {
                    figure.phase = index / 60 + (index >= 876 ? 240 : index >= 684 ? 180 : index >= 492 ? 120 : index >= 300 ? 60 : 0);
                } else {
                    // Start music while leaning, stop with hands behind back and
                    // start again from the pockets. No real player is involved.
                    if (index === 22 || index === 37) surface.listening = true;
                    if (index === 29) surface.listening = false;
                    figure.phase = stills[index];
                }
                shot.restart();
            });
        }
    }
}
