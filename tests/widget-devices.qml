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
        width: 1060; height: 406
        color: "#172233"
        property bool conceal: false
        QtObject {
            id: link
            property var desktop: ({})
            property int performanceClients: 0
            property PhoneLink phone: PhoneLink { executable: "" }
            function privateOn(output: string):bool { return win.conceal; }
            property var samples: Array.from({length:31}, (_,i) => ({
                time_ms:i*2000, cpu:Math.round(27+12*Math.sin(i)+i%3*7), cpu_temp:51,
                ram:{used:17600000000+i*42000000,total:34359738368},
                gpu:Math.round(44+23*Math.cos(i*1.56)), gpu_temp:65,
                network:{iface:"enp3s0",rx:5500000+Math.sin(i)*4000000,tx:1500000+Math.sin(i*2)*1300000}
            }))
        }
        Grid {
            id: grid
            anchors.centerIn: parent
            columns: 3; spacing: 18
            Repeater {
                id: rows
                model: [{kind:"graph",face:"cpu"},{kind:"graph",face:"ram"},{kind:"graph",face:"gpu"},
                        {kind:"network"},{kind:"bluetooth"},{kind:"phone"}]
                WidgetFace {
                    required property var modelData
                    width: 324; height: 168
                    spec: Object.assign({opacity:94},modelData)
                    link: win.serviceLink
                    status: ({adapter:{enabled:true},devices:{values:[
                        {name:"QuietComfort",icon:"audio-headset",connected:true,batteryAvailable:true,battery:.8},
                        {name:"MX Master",icon:"input-mouse",connected:true,batteryAvailable:true,battery:.42}
                    ]}})
                    media: ({})
                    clock: ({})
                    weather: ({})
                }
            }
        }
        readonly property var serviceLink: link
        TestCase {
            id: checks
            when: false
            Timer { interval: 200; running: true; onTriggered: {
                try { checks.check(); } catch(e) { console.error(e.stack); Qt.exit(1); }
            } }
            function check() {
                tryCompare(link,"performanceClients",4);
                tryCompare(link.phone,"clients",1);
                link.phone.online = true;
                link.phone.restricted = true;
                link.phone.devices = [{paired:false,online:true,name:"Unknown"},
                    {paired:true,online:true,name:"Pixel",charge:72,charging:true,signal:3,can:["ring"]}];
                const phone = findChild(rows.itemAt(5),"desktopPhone");
                compare(phone.title,"Pixel");
                verify(phone.detail.includes("72"));
                verify(findChild(phone,"widgetPhone-ring").visible);
                wait(200);
                let saved = false;
                win.contentItem.grabToImage(r=> saved = r.saveToFile(Quickshell.env("HOME")+"/devices.png"));
                tryVerify(()=>saved);
                win.conceal = true;
                compare(phone.title,"Телефон");
                link.phone.devices = [{paired:true,online:false,can:[]}];
                verify(!phone.connected && !phone.actions);
                link.desktop = {perches:{"":{fullscreen:true}}};
                tryCompare(link,"performanceClients",0);
                tryCompare(link.phone,"clients",0);
                link.desktop = {};
                tryCompare(link.phone,"clients",1);
                grid.visible = false;
                tryCompare(link,"performanceClients",0);
                tryCompare(link.phone,"clients",0);
                grid.visible = true;
                tryCompare(link.phone,"clients",1);
                tryCompare(link,"performanceClients",4);
                console.log("DEVICES_PASS");
                Qt.exit(0);
            }
        }
    }
}
