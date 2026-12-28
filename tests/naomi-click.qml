pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "layout"

ShellRoot {
    NaomiOverlay {
        id: surface
        preferences: ({naomi_enabled: true, naomi_tracking: false})
        Timer {
            interval: 250
            running: true
            onTriggered: {
                try { test.exercise(); }
                catch (error) { console.error(error, error.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function exercise() {
                tryVerify(() => surface.actor?.ready === true);
                const figure = surface.actor;
                mouseClick(figure, 136, 120, Qt.LeftButton);
                wait(80);
                verify(!figure.changingPose && figure.pose === 0);
                mouseClick(figure, 136, 120, Qt.RightButton);
                tryVerify(() => figure.changingPose && figure.ready);
                tryVerify(() => !figure.changingPose && figure.pose === 1);
                mouseClick(figure, 90, 110, Qt.RightButton);
                tryVerify(() => !figure.changingPose && figure.pose === 2);
                surface.musicPlaying = true;
                tryVerify(() => figure.pose === 0 && figure.headphonesProgress > 0.1, 6000);
                mouseClick(figure, 136, 120, Qt.RightButton);
                wait(120);
                verify(!figure.changingPose);
                tryVerify(() => figure.pose === 1 && figure.headphonesProgress === 1, 5000);
                surface.animate = false;
                mouseClick(figure, 136, 120, Qt.RightButton);
                verify(!figure.changingPose && figure.pose === 1);
                console.log("NAOMI_CLICK_PASS");
                Qt.quit();
            }
        }
    }
}
