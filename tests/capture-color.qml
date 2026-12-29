pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules"

ShellRoot {
    Window {
        visible: true
        width: 640
        height: 480
        RegionPicker {
            id: picker
            property string chosen: ""
            property int copied: 0
            anchors.fill: parent
            video: false
            output: "test"
            framePath: Quickshell.env("HOME") + "/frame.ppm"
            canApplyAccent: true
            onApplyAccent: hex => chosen = hex
            onCommit: console.error("Unexpected PNG commit")
            onDismiss: copied++
        }
        Timer {
            running: true
            interval: 180
            onTriggered: {
                try { test.check() }
                catch (error) { console.error(error.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function check() {
                const scale = Number(Quickshell.env("HOSHIRA_SCALE"));
                const x = Math.floor(121*scale/100), y = Math.floor(93*scale/100);
                const inspect = () => findChild(picker, "shotPicker");
                keyClick(Qt.Key_I);
                tryVerify(() => !!inspect());
                const tool = inspect();
                mouseMove(tool,121,93);
                tryCompare(tool,"rgb","rgb(" + x + ", " + y + ", 19)");
                keyClick(Qt.Key_Right);
                tryCompare(tool,"rgb","rgb(" + (x+1) + ", " + y + ", 19)");
                keyClick(Qt.Key_A);
                tryCompare(tool,"confirming",true);
                verify(!picker.chosen);
                mouseClick(findChild(tool,"applyShotAccent"));
                compare(picker.chosen,tool.hex);
                keyClick(Qt.Key_Escape);
                keyClick(Qt.Key_Escape);
                tryVerify(() => !inspect());
                picker.selection = Qt.rect(10,20,300,160);
                wait(50);
                mouseClick(findChild(picker,"shotMore"));
                wait(80);
                mouseClick(findChild(picker,"openShotPicker"));
                tryVerify(() => !!inspect());
                mouseClick(inspect(),121,93,Qt.LeftButton,Qt.ShiftModifier);
                tryCompare(picker,"copied",1);
                compare(Quickshell.clipboardText,"rgb(" + x + ", " + y + ", 19)");
                inspect().pointAt(0,0);
                keyClick(Qt.Key_Return);
                tryCompare(picker,"copied",2);
                compare(Quickshell.clipboardText,"#000013");
                console.log("COLOR_PASS", scale);
            }
        }
    }
}
