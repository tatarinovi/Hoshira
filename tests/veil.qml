pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "modules/desktop"

ShellRoot {
    Window {
        id: win
        visible: true
        width: 640
        height: 360
        WeatherVeil { id: sky; anchors.fill: parent; kind: "sakura" }
        Timer {
            interval: 180
            running: true
            repeat: true
            property int step: 0
            property real previous: 0
            onTriggered: {
                // Follow the same particle through live preview changes.
                const y = sky.children[1].y;
                if (step % 2) {
                    const rising = sky.kind === "fireflies";
                    if (!(rising ? y < previous : y > previous)) {
                        console.error(sky.kind, previous, y);
                        Qt.exit(1);
                        return;
                    }
                    if (step === 5) {
                        console.log("VEIL_PASS");
                        Qt.quit();
                        return;
                    }
                    sky.kind = step === 1 ? "fireflies" : "snow";
                }
                previous = y;
                ++step;
            }
        }
    }
}
