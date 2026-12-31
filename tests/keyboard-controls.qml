pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules"
import "design"

ShellRoot {
    Window {
        visible: true
        id: win
        width: 740
        height: 460
        color: Tokens.panel
        RegionPicker {
            id: picker
            video: true
            output: "test"
            anchors.fill: parent
            property int starts: 0
            onAccept: starts++
        }
        Item { id: anchor; width: win.width; height: 40 }
        TrayMenu {
            id: tray
            atTop: true
            parent: anchor
            property string picked: ""
            handle: ({
                children: [
                    {text:"A",enabled:false,isSeparator:false,hasChildren:false},
                    {text:"B",enabled:true,isSeparator:false,hasChildren:true,children:[{text:"B1",enabled:true,isSeparator:false,hasChildren:false}]},
                    {text:"",enabled:false,isSeparator:true,hasChildren:false},
                    {text:"C",enabled:true,isSeparator:false,hasChildren:false}
                ],
                pick: label => tray.picked = label
            })
        }
        Timer {
            interval: 180
            running: true
            onTriggered: {
                try { test.check(); }
                catch (e) { console.error(String(e),e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function expectFocus(label) {
                tryVerify(() => win.activeFocusItem?.text === label);
            }
            function capture(name) {
                const dir = Quickshell.env("HOSHIRA_TEST_SHOTS");
                if (dir) {
                    wait(230);
                    grabImage(win.contentItem).save(dir+"/"+name+".png");
                }
            }
            function check() {
                picker.forceActiveFocus();
                keyClick(Qt.Key_F);
                compare(picker.ready,true);
                keyClick(Qt.Key_Tab);
                verify(win.activeFocusItem !== picker);
                for (let n=0; n<8 && win.activeFocusItem?.text !== "Микрофон"; ++n) keyClick(Qt.Key_Tab);
                expectFocus("Микрофон");
                capture("record-mic");
                keyClick(Qt.Key_Return);
                verify(picker.microphone);
                keyClick(Qt.Key_Enter);
                verify(!picker.microphone);
                compare(picker.starts,0);
                keyClick(Qt.Key_Backtab);
                verify(win.activeFocusItem?.text !== "Микрофон");
                for (let n=0; n<10 && win.activeFocusItem?.text !== "Начать запись"; ++n) keyClick(Qt.Key_Tab);
                expectFocus("Начать запись");
                keyClick(Qt.Key_Return);
                compare(picker.starts,1);
                picker.reset();
                Tokens.prefs = {text_size:17};
                win.width=360;
                wait(160);
                capture("record-narrow");
                win.width=480;
                picker.visible=false;
                anchor.forceActiveFocus();
                tray.open();
                tryCompare(tray,"opened",true);
                expectFocus("B");
                keyClick(Qt.Key_Down);
                expectFocus("C");
                keyClick(Qt.Key_Up);
                expectFocus("B");
                verify(win.activeFocusItem.background.border.width > 0);
                capture("tray-focus");
                keyClick(Qt.Key_Right);
                expectFocus("B1");
                capture("tray-sub");
                keyClick(Qt.Key_Left);
                expectFocus("B");
                keyClick(Qt.Key_Return);
                expectFocus("B1");
                keyClick(Qt.Key_Escape);
                expectFocus("B");
                verify(tray.visible);
                keyClick(Qt.Key_Down);
                keyClick(Qt.Key_Return);
                tryCompare(tray,"visible",false);
                compare(tray.picked,"C");
                tryCompare(anchor, "activeFocus", true);
                tray.open();
                tryCompare(tray,"opened",true);
                expectFocus("B");
                keyClick(Qt.Key_Escape);
                tryCompare(tray,"visible",false);
                tryCompare(anchor, "activeFocus", true);
                console.log("KEYBOARD_CONTROLS_PASS");
            }
        }
    }
}
