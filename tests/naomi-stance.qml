pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "layout"
import "modules/naomi"

ShellRoot {
    StreetStance {
        id: pace
        phase: 0
        enabled: true
        listening: false
        busy: false
        glanceTime: 0
        interval: 15
    }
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
            function checkTiming(destination, lastFrame) {
                const forward = pace.pose < destination;
                const start = pace.phase + 3.2;
                pace.startStep(destination, start);
                pace.phase = start;
                compare(pace.destination, destination);
                compare(pace.sway, 1);
                for (let i = 0; i <= lastFrame; ++i) {
                    pace.phase = start + (5 + i) / 60;
                    compare(pace.frame, forward ? i : lastFrame - i);
                    verify(pace.sway < 0.0001);
                    if (lastFrame === 79) {
                        compare(pace.sheet, "step-across");
                        // A detour through the pockets would move the head too far.
                        verify(pace.blend(667, 486, 502.625) >= 502.625);
                    }
                }
                pace.phase = start + pace.duration + 0.01;
                compare(pace.pose, destination);
                compare(pace.sway, 1);
            }
            function exercise() {
                checkTiming(1, 59);
                checkTiming(2, 49);
                checkTiming(0, 79);
                checkTiming(2, 79);
                checkTiming(1, 49);
                checkTiming(0, 59);
                pace.phase = 100;
                verify(!pace.changing);
                pace.glanceTime = 5;
                pace.phase = 101;
                verify(pace.changing && pace.destination !== pace.pose);
                tryVerify(() => surface.actor?.ready === true);
                const mask = surface.mask;
                verify(mask && !mask.item && !mask.width && !mask.height && !mask.regions.length);
                const figure = surface.actor;
                mouseClick(figure, 136, 120, Qt.LeftButton);
                wait(80);
                verify(!figure.changingPose && figure.pose === 0);
                mouseClick(figure, 136, 120, Qt.RightButton);
                wait(80);
                verify(!figure.changingPose && figure.pose === 0);
                figure.phase = 65;
                tryVerify(() => figure.changingPose && figure.ready);
                tryVerify(() => !figure.changingPose && figure.pose !== 0);
                surface.musicPlaying = true;
                tryVerify(() => figure.pose === 0 && figure.headphonesProgress > 0.1, 6000);
                mouseClick(figure, 136, 120, Qt.RightButton);
                tryVerify(() => figure.headphonesProgress === 1, 5000);
                verify(!figure.changingPose && figure.pose === 0);
                surface.animate = false;
                mouseClick(figure, 136, 120, Qt.RightButton);
                verify(!figure.changingPose && figure.pose === 0);
                console.log("NAOMI_STANCE_PASS");
                Qt.quit();
            }
        }
    }
}
