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
        readonly property var stills: [0, 62.6, 65, 65.30, 65.36, 65.57, 65.85, 66.2, 77.6,
            137, 140, 140.35, 141, 142, 152.6, 215, 215.35, 216, 225,
            230, 290, 290.35, 291, 365, 365.35, 366, 367, 367.35, 368,
            440, 441, 442, 442.35, 443]
        interval: index ? 5 : 350
        running: !!root.capture && !!surface.actor?.ready && index === 0
        onTriggered: {
            const figure = surface.actor;
            if (!index) figure.automaticPoses = true;
            figure.grabToImage(result => {
                if (!root.video) console.log("STANCE", index, figure.pose, figure.changingPose, figure.headphonesProgress);
                if (!result.saveToFile(root.capture + "/" + index + ".png")) { Qt.exit(1); return; }
                if (++index === (root.video ? 900 : stills.length)) {
                    console.log("STREET_CAPTURE_PASS"); Qt.quit(); return;
                }
                // Skip 60s (a whole number of breathing, blink and glance cycles).
                if (root.video) {
                    figure.phase = index / 60 + (index >= 780 ? 180 : index >= 540 ? 120 : index >= 300 ? 60 : 0);
                } else {
                    // Start music while leaning, stop with hands behind back and
                    // start again from the pockets. No real player is involved.
                    if (index === 19 || index === 31) surface.listening = true;
                    if (index === 26) surface.listening = false;
                    figure.phase = stills[index];
                }
                shot.restart();
            });
        }
    }
}
