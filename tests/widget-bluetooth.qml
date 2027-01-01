pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/desktop"
import "design"

ShellRoot {
    Window {
        id: win
        width: 420; height: 240
        visible: true
        color: "#1b2f43"
        QtObject {
            id: source
            property var adapter: null
            property var devices: ({values: []})
        }
        QtObject {
            id: mouse
            property string name: "MX Master"
            property string icon: "input-mouse"
            property bool connected: true
            property bool batteryAvailable: true
            property real battery: 0
        }
        Rectangle {
            anchors.centerIn: parent
            width: card.width + 32; height: card.height + 24
            color: Tokens.surface
            radius: 20
            WidgetBluetooth {
                id: card
                width: 320; height: 180
                anchors.centerIn: parent
                status: source
            }
        }
        Timer {
            running: true; interval: 150
            onTriggered: {
                try { check.exercise(); }
                catch (e) { console.error(e.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: check
            when: false
            function exercise() {
                compare(card.summary,"Нет адаптера");
                source.adapter = {enabled:false};
                compare(card.summary,"Выключен");
                source.adapter = {enabled:true};
                compare(card.summary,"Нет подключений");
                source.devices = {values:[
                    {connected:false, name:"Offline"},
                    mouse,
                    {connected:true, name:"AirPods Pro", icon:"audio-headphones", batteryAvailable:true, battery:0.846},
                    {connected:true, name:"Keychron K8", icon:"input-keyboard", batteryAvailable:false, battery:0.33},
                    {connected:true, name:"Gamepad", icon:"input-gaming", batteryAvailable:true, battery:0.15},
                    {connected:true, name:"Other"}
                ]};
                tryVerify(() => !!findChild(card,"btRow-3"));
                compare(card.summary,"Подключено 5");
                verify(!findChild(card,"btRow-4"));
                const charge = i => findChild(card,"btCharge-" + i);
                compare(charge(0).text,"0%");
                compare(charge(1).text,"85%");
                verify(!charge(2).visible);
                compare(charge(3).color,Tokens.warning);
                mouse.battery = 50;
                verify(!charge(0).visible);
                mouse.battery = 0.6;
                compare(charge(0).text,"60%");
                wait(100);
                let done = false;
                win.contentItem.grabToImage(r => done = r.saveToFile(Quickshell.env("HOME")+"/bluetooth.png"));
                tryVerify(() => done);
                card.width = 156; card.height = 100;
                mouse.name = "<b>Long</b>".repeat(10);
                tryVerify(() => !findChild(card,"btRow-2"));
                wait(60);
                verify(!charge(0).truncated && charge(0).x + charge(0).width <= card.width + 1);
                mouse.connected = false;
                tryCompare(card.connected,"length",4);
                compare(charge(0).text,"85%");
                card.visible = false;
                compare(card.connected.length,0);
                card.visible = true;
                compare(card.connected.length,4);
                source.adapter = null;
                compare(card.connected.length,0);
                console.log("BLUETOOTH_WIDGET_PASS");
                Qt.exit(0);
            }
        }
    }
}
