pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "services"
import "modules/desktop"

ShellRoot {
    Window {
        id: win
        visible: true
        width: 2560
        height: 1440
        CoreLink { id: core }
        QtObject {
            id: apps
            readonly property var link: core
            readonly property var outputs: []
            property string output: ""
        }
        AssistantService { id: client; launcher: apps; executable: core.executable }
        WidgetEditor {
            id: editor
            anchors.fill: parent
            link: core
            output: "TEST"
            clock: ClockSource { showSeconds: false }
            media: ({player:null})
            weather: ({})
            property bool dismissed: false
            onDismiss: dismissed = true
        }
        Timer { interval: 180; running: true; onTriggered: test.checkStorage() }
        TestCase {
            id: test
            when: false
            function checkStorage() {
                tryCompare(core,"ready",true);
                editor.load();
                const phase = Quickshell.env("HOSHIRA_TEST_PHASE");
                if (phase==="write") {
                    editor.category = 4;
                    tryVerify(() => !!findChild(editor,"desktopEffect-snow"));
                    findChild(editor,"desktopEffect-snow").click();
                    compare(editor.effect, "snow");
                    compare(core.preferences.desktop_effect ?? "", "");
                    editor.undo();
                    compare(editor.effect, "");
                    editor.redo();
                    compare(editor.effect, "snow");
                    editor.add("visualizer");
                    editor.toggleLock(0);
                    editor.add("visualizer");
                    editor.change(1,{visualizer_style:"aura"});
                    editor.add("calendar");
                    editor.change(2,{face:"month",x:1000,y:1000,width:710,height:590});
                    editor.add("note");
                    editor.writing=-1;
                    editor.reorder(3,2);
                    editor.add("music", "vinyl");
                    editor.add("weather", "forecast");
                    editor.add("graph","cpu");
                    editor.chooseFace("swap");
                    editor.add("network");
                    editor.add("bluetooth");
                    editor.add("phone");
                    editor.add("scene","turntable");
                    editor.change(10,{width:920,height:300,visualizer_style:"ring",behind_object:true});
                    editor.add("music","poster");
                    editor.restyle(["cover"],"disc");
                    editor.restyle(["widget_color"],"cover");
                    editor.restyle(["plate_shape"],"line");
                    tryCompare(core,"performanceClients",2);
                    editor.toggleVisibility(6);
                    tryCompare(core,"performanceClients",1);
                    editor.toggleVisibility(6);
                    editor.save();
                    tryCompare(editor,"dismissed",true);
                    client.models = [{id:"demo/model"}];
                    client.togglePin("demo/model");
                    tryVerify(()=>client.pinnedModels.includes("demo/model"));
                    client.toggleSessionPin("ses_test");
                    tryVerify(()=>client.pinnedSessions.includes("ses_test"));
                }
                compare(core.preferences.desktop_effect, "snow");
                compare(client.pinnedModels[0],"demo/model");
                compare(client.pinnedSessions[0],"ses_test");
                compare(editor.saved[0].visualizer_style,"curtain");
                verify(editor.saved[0].locked);
                compare(editor.saved[1].visualizer_style,"aura");
                compare(editor.saved[2].kind,"note");
                compare(editor.saved[3].kind,"calendar");
                compare(editor.saved[3].face,"month");
                compare(editor.saved[4].face,"vinyl");
                compare(editor.saved[5].face,"forecast");
                compare(editor.saved[6].face,"swap");
                compare(editor.saved[7].kind,"network");
                compare(editor.saved[8].kind,"bluetooth");
                compare(editor.saved[9].kind,"phone");
                compare(editor.saved[10].face,"turntable");
                compare(editor.saved[10].visualizer_style,"ring");
                compare(editor.saved[10].width,920);
                compare(editor.saved[11].face,"poster");
                compare(editor.saved[11].cover,"disc");
                compare(editor.saved[11].widget_color,"cover");
                compare(editor.saved[11].plate_shape,"line");
                compare(editor.saved[10].behind_object,true);
                tryCompare(core.phone,"clients",1);
                tryCompare(core,"performanceClients",2);
                const graph = findChild(findChild(editor,"desktopCard-0"),"audioVisualizer");
                tryCompare(graph,"width",2560);
                compare(graph.height,605);
                const edges = findChild(editor,"desktopCard-1");
                const calendar = findChild(editor,"desktopCard-3");
                const before = JSON.stringify(editor.draft);
                for(const size of [[2048,1152],[1280,720],[720,1080],[2560,1440]]) {
                    win.width=size[0];
                    win.height=size[1];
                    tryCompare(edges,"width",size[0]);
                    tryCompare(edges,"height",size[1]);
                    compare(graph.width,size[0]);
                    const corner = calendar.mapToItem(editor,calendar.width,calendar.height);
                    compare(corner.x,size[0]-16);
                    compare(corner.y,size[1]-72);
                    compare(JSON.stringify(editor.draft),before);
                }
                compare(calendar.height,590);
                compare(calendar.width,710);
                console.log("SAVE_PASS",phase);
                Qt.quit();
            }
        }
    }
}
