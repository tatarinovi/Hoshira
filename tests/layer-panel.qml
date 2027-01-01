pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/desktop"
import "services"

ShellRoot {
    Window {
        id: win
        width: 420
        height: 550
        visible: true
        color: "#22354c"
        property var wallpapers: ({})
        property var preferences: ({})
        property bool ready: true
        property int writes: 0
        function setOption(name:string, value:var):void {
            if (name !== "wall_layers") Qt.exit(2);
            preferences = ({wall_layers:value});
            ++writes;
        }
        LayerPlan { id: plan; link: win }
        LayerInspector { id: panel; anchors.centerIn: parent; width:364; maxHeight:520; plan:plan }
        TestCase {
            name: "Panel"
            when: win.visible
            function shot(tag) {
                wait(100);
                let saved = false;
                win.contentItem.grabToImage(r => saved = r.saveToFile(Quickshell.env("HOME") + "/panel-" + tag + ".png"));
                tryVerify(() => saved);
            }
            function test_panel() {
                plan.open("DP-1");
                tryVerify(() => !plan.operation && plan.runtime);
                const action = findChild(panel,"layerPrimary");
                shot("initial");
                action.click();
                tryVerify(() => plan.progress > 0 && plan.downloading && plan.activate);
                shot("during");
                action.click();
                tryVerify(() => !plan.operation);
                verify(!plan.installed);
                plan.download(true);
                win.wallpapers = ({"*":"/other.png"});
                tryVerify(() => plan.installed && !plan.operation);
                compare(win.writes,0);
                verify(!plan.layers.busy);
                win.wallpapers = ({});
                action.click();
                tryVerify(() => panel.activeLayer);
                compare(win.writes,1);
                shot("active");
                action.click();
                tryVerify(() => !panel.activeLayer);
                compare(win.writes,2);
                plan.download(true);
                plan.opened = false;
                tryVerify(() => win.writes === 3);
                plan.open("DP-1");
                tryVerify(() => panel.activeLayer);
                compare(plan.profile, "balanced");
                verify(plan.layers.manual);
                verify(findChild(panel,"editLayerMask").visible);
                findChild(panel,"layerProfile-light").click();
                tryVerify(() => !plan.operation && plan.profile === "light");
                compare(win.writes,3);
                findChild(panel,"layerProfile-high").click();
                tryVerify(() => !plan.operation && plan.profile === "high");
                compare(plan.sizes.length,3);
                compare(plan.missingBytes,329348243);
                panel.details = true;
                shot("quality");
                action.click();
                verify(!plan.operation && !plan.layers.busy);
                compare(win.writes,3);
                action.click();
                tryVerify(() => plan.layers.activeProfile === "high" && panel.activeLayer);
                verify(!plan.layers.manual);
                compare(win.writes,4);
                plan.open("DP-1");
                tryVerify(() => !plan.operation && plan.profile === "high");
                console.log("LAYER_PANEL_PASS");
                Qt.exit(0);
            }
            function cleanupTestCase() { if (win.writes !== 4 || !panel.activeLayer) Qt.exit(7); }
        }
    }
}
