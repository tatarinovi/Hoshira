pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/desktop"

ShellRoot {
    Window {
        id: win
        width: 1120
        height: 760
        visible: true
        property int closes: 0
        QtObject {
            id: layer
            property string path: Quickshell.env("HOME") + "/test #1.png"
            property string root: Quickshell.env("HOME") + "/cache/hoshira/layers"
            property string token: Quickshell.env("MASK_INITIAL")
            readonly property string identity: JSON.stringify([path,token])
            property var link: ({ready:true})
            function save(value: string): void { token = value; }
        }
        Loader {
            id: slot
            anchors.fill: parent
            sourceComponent: LayerMaskEditor {
                layers: layer
                onDismiss: { ++win.closes; slot.active = false; }
            }
        }
        TestCase {
            name: "Mask"
            when: win.visible
            function test_editor() {
                tryVerify(() => slot.item?.editable);
                const target = findChild(slot.item,"maskInput");
                const w = target.width, h = target.height;
                verify(w > 700 && h > 470);
                mousePress(target,w*.2,h*.5);
                mouseMove(target,w*.24,h*.5);
                mouseRelease(target,w*.24,h*.5);
                compare(slot.item.actions.length,1);
                findChild(slot.item,"mask-erase").click();
                mouseClick(target,w*.5,h*.5);
                compare(slot.item.actions.length,2);
                verify(slot.item.actions[1].erase);
                findChild(slot.item,"mask-lasso").click();
                mousePress(target,w*.7,h*.5);
                mouseMove(target,w*.8,h*.3);
                mouseMove(target,w*.9,h*.5);
                mouseRelease(target,w*.85,h*.6);
                verify(slot.item.actions[2].points.length>=24);
                findChild(slot.item,"maskUndo").click();
                compare(slot.item.actions.length,2);
                findChild(slot.item,"maskRedo").click();
                compare(slot.item.actions.length,3);
                slot.item.cancel();
                verify(slot.item.confirm);
                slot.item.cancel();
                verify(!slot.item.confirm);
                wait(120);
                let saved = false;
                win.contentItem.grabToImage(r => saved = r.saveToFile(Quickshell.env("HOME") + "/preview.png"));
                tryVerify(() => saved);
                const initial = layer.token;
                findChild(slot.item,"maskSave").click();
                tryCompare(win,"closes",1);
                verify(layer.token !== initial);
                slot.active = true;
                tryVerify(() => slot.item?.editable);
                findChild(slot.item,"maskReset").click();
                compare(slot.item.base,initial);
                tryVerify(() => slot.item.editable);
                findChild(slot.item,"maskSave").click();
                tryCompare(win,"closes",2);
                compare(layer.token,initial);
                slot.active = true;
                tryVerify(() => slot.item?.editable);
                mouseClick(findChild(slot.item,"maskInput"),100,100);
                slot.item.save();
                slot.item.cancel();
                tryCompare(win,"closes",3);
                compare(layer.token,initial);
                slot.active = true;
                tryVerify(() => slot.item?.editable);
                layer.path += ".other";
                tryCompare(win,"closes",4);
                compare(layer.token,initial);
                console.log("MASK_EDITOR_PASS");
                Qt.exit(0);
            }
            function cleanupTestCase() { if (win.closes !== 4) Qt.exit(9); }
        }
    }
}
