pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/desktop"
import "services"

ShellRoot {
    Window {
        id: win
        width: 1600
        height: 960
        visible: true
        CoreLink { id: core }
        LayerPlan { id: job; link: core }
        Loader {
            id: gallery
            active: false
            anchors.fill: parent
            focus: true
            sourceComponent: WallpaperStrip {
                link: core
                plan: job
                output: "TEST"
                onDismiss: gallery.active = false
            }
        }
        Timer {
            interval: 180
            running: true
            onTriggered: {
                try { test.exercise(); }
                catch (error) { console.error(error.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function exercise() {
                tryCompare(core,"ready",true);
                const path = Quickshell.env("HOME") + "/test #1.png";
                const token = Quickshell.env("MASK_INITIAL");
                core.send({v:1,op:"set",key:"wallpapers",value:{"*":path}});
                tryVerify(()=>core.wallpapers["*"] === path);
                const mapping = {};
                mapping[path] = token;
                core.setOption("wall_layers", mapping);
                tryVerify(()=>core.preferences.wall_layers[path] === token);
                gallery.active = true;
                const panel = findChild(gallery,"editLayerMask");
                const loader = findChild(gallery,"maskEditorLoader");
                tryVerify(()=>panel.visible && panel.enabled);
                panel.click();
                tryVerify(()=>loader.item?.editable);
                keyClick(Qt.Key_Left);
                keyClick(Qt.Key_Escape);
                tryCompare(loader,"active",false);
                verify(gallery.active);
                panel.click();
                tryVerify(()=>loader.item?.editable);
                const canvas = findChild(loader,"maskInput");
                mouseDrag(canvas,canvas.width*.2,canvas.height*.3,60,40);
                const save = findChild(loader,"maskSave");
                tryVerify(()=>save.enabled);
                save.click();
                tryCompare(loader,"active",false);
                tryCompare(job.layers,"manual",true);
                verify(job.layers.token !== token);
                compare(job.layers.activeProfile,"balanced");
                tryVerify(()=>panel.visible && panel.enabled);
                panel.click();
                tryVerify(()=>loader.item?.editable);
                findChild(loader,"maskReset").click();
                tryVerify(()=>findChild(loader,"maskSave").enabled);
                findChild(loader,"maskSave").click();
                tryCompare(loader,"active",false);
                tryCompare(job.layers,"token",token);
                tryVerify(()=>!!job.layers.front.toString());
                compare(job.layers.manual,false);
                compare(core.wallpapers["*"],path);
                console.log("LAYER_GALLERY_PASS");
                Qt.quit();
            }
        }
    }
}
