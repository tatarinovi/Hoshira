import QtQuick
import QtTest
import Quickshell
import "modules"

ShellRoot {
    Window {
        id: window
        visible: true
        width: 414
        height: 400
        color: "#202835"
        NetworkQuickPage {
            id: page
            property string configured: ""
            onConfigure: section => configured = section
            availableHeight: 364
            height: Math.min(availableHeight, implicitHeight)
            x: 16
            y: 16
            width: 382
            service: QtObject {
                id: net
                property var wired: [{name:"eth0", connected:true}]
                property var wifi: ({connected:false})
                property bool wifiEnabled: true
                property bool canWifi: true
                property bool scanning: false
                property int joined: -1
                property var accessPoints: Array.from({length:12}, (_,i) => ({
                    id:i, name:["Kitsune 5G","Home_2.4","Studio","Guest"][i] ?? "Сеть " + i,
                    known:i === 0, connected:false, signalStrength:1-i/12, stateChanging:false
                }))
                function needsKey(ap) { return !ap.known && securedWifi(ap); }
                function securedWifi(ap) { return ap.id !== 3; }
                function refreshWifi(state) { scanning = state; }
                function toggleWifi() { wifiEnabled = !wifiEnabled; }
                function join(ap, password) { joined = ap.id; }
                property Sakura sakura: Sakura {}
                property QtObject ngate: QtObject {
                    property bool available: true
                    property bool running: false
                    property bool active: false
                    property bool busy: false
                    property bool known: true
                    property string detail: "NGate"
                    property string error: ""
                    function toggle() { running = true; active = !active; }
                    function refresh() {}
                }
                property QtObject wireguard: QtObject {
                    property bool available: true
                    property bool busy: false
                    property bool active: true
                    property bool canToggle: true
                    property string selectedName: "office"
                    property string error: ""
                    function toggle() { active = !active; }
                }
                property QtObject throne: QtObject {
                    property var choices: []
                    property bool available: true
                    property bool busy: false
                    property bool active: true
                    property bool needsKey: false
                    property bool tunEnabled: true
                    property string profileName: "Helsinki"
                    property string error: ""
                    function toggle() { active = !active; }
                    function setTunEnabled(value) { tunEnabled = value; }
                }
            }
        }
        BluetoothQuickPage {
            id: bt
            visible: false
            x: 16; y: 16; width: 382
            scanning: false
            onScanRequested: scanning = !scanning
            service: QtObject {
                property QtObject adapter: QtObject { property bool enabled: true }
                property var devices: ({values:[
                    {name:"WH-1000XM5",connected:true,paired:true},
                    {name:"MX Master 3",connected:false,paired:true},
                    {name:"Keychron K2",connected:false,paired:false}
                ]})
                function toggleBluetooth() { adapter.enabled = !adapter.enabled; }
            }
        }
        SoundPage {
            id: sound
            visible: false
            x: 16; y: 16; width: 382
            audio: QtObject {
                property var sink: ({isSink:true,description:"Наушники",audio:{volume:0.68}})
                property var microphone: ({isSink:false,description:"USB Audio",audio:{volume:0.42}})
                property var audioDevices: [sink,microphone,{isSink:true,name:"HDMI"}]
                property bool available: true
                property bool inputAvailable: true
                property bool muted: false
                property bool inputMuted: false
                property var playbackGroups: [{name:"Telegram",icon:""},{name:"Firefox",icon:""}]
                function groupMuted(group) { return false; }
                function groupVolume(group) { return group.name === "Telegram" ? 0.75 : 0.38; }
            }
        }
        Timer {
            interval: 250
            running: true
            onTriggered: {
                try { test.runChecks(); } catch (e) { console.error(e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function runChecks() {
                const control = name => findChild(page,name);
                net.sakura.refresh();
                tryCompare(net.sakura,"available",true);
                const agent = control("sakuraToggle");
                verify(agent.visible && agent.selected);
                const wifi = control("wifiExpand");
                const list = control("wifiNetworks");
                verify(wifi.visible && wifi.enabled && wifi.text.includes("Нет подключения"));
                compare(list.count,0);
                wifi.click();
                tryCompare(list,"count",12);
                wait(180);
                verify(net.scanning && list.contentHeight > list.height);
                const path = Quickshell.env("HOSHIRA_NETWORK_SHOT");
                if (path) grabImage(window.contentItem).save(path);
                verify(page.height <= 364);
                const before = control("tunToggle").mapToItem(page,0,0).y;
                list.positionViewAtEnd();
                verify(list.contentY > 0);
                compare(control("tunToggle").mapToItem(page,0,0).y,before);
                list.positionViewAtBeginning();
                page.availableHeight = 950;
                tryVerify(() => !list.interactive && list.height >= list.contentHeight);
                verify(page.height > 364 && page.height < 950);
                wait(80);
                list.itemAtIndex(0).click();
                compare(net.joined,0);
                list.itemAtIndex(1).click();
                const password = control("wifiPassword");
                tryCompare(password,"visible",true);
                password.text = "synthetic";
                wifi.click();
                verify(!net.scanning && password.text === "");
                agent.click();
                tryCompare(net.sakura,"busy",false);
                verify(!agent.selected && !net.ngate.running && net.throne.active && !control("ngateToggle").enabled);
                agent.click();
                tryCompare(net.sakura,"busy",false);
                verify(!agent.selected && !!net.sakura.error);
                agent.click();
                tryCompare(net.sakura,"busy",false);
                verify(agent.selected && !net.sakura.error);
                control("ngateToggle").click();
                verify(net.ngate.running && net.ngate.active && net.throne.active);
                agent.click();
                verify(agent.selected && !net.sakura.busy && !!net.sakura.error);
                control("ngateToggle").click();
                verify(net.ngate.running && !net.ngate.active);
                control("tunToggle").click();
                verify(!net.throne.tunEnabled && net.throne.active);
                control("rawlineToggle").click();
                verify(!net.throne.active && !net.throne.tunEnabled);
                control("wireguardToggle").click();
                verify(!net.wireguard.active);
                wifi.click();
                control("wifiToggle").click();
                verify(!net.scanning && !page.expanded && wifi.visible);
                net.wifi = null;
                verify(!wifi.visible);
                net.wireguard.selectedName = "";
                net.throne.error = "Нужен ключ";
                control("configure-WireGuard").click();
                compare(page.configured,"WireGuard");
                control("configure-Rawline").click();
                compare(page.configured,"Rawline");
                net.throne.error = "";
                verify(!control("configure-Rawline").visible && control("configure-WireGuard").visible);
                page.visible = false;
                bt.visible = true;
                wait(180);
                if (path) grabImage(window.contentItem).save(path + ".bt.png");
                const scan = findChild(bt,"bluetoothScan");
                scan.click();
                verify(bt.scanning);
                scan.click();
                findChild(bt,"bluetoothToggle").click();
                verify(!bt.powered && !scan.visible);
                bt.visible = false;
                sound.visible = true;
                wait(180);
                if (path) grabImage(window.contentItem).save(path + ".sound.png");
                const collapsed = sound.height;
                findChild(sound,"outputChooser").click();
                tryVerify(() => sound.height > collapsed);
                findChild(sound,"inputChooser").click();
                compare(sound.expanded,1);
                findChild(sound,"inputChooser").click();
                tryCompare(sound,"height",collapsed);
                console.log("NETWORK_QUICK_PASS");
            }
        }
    }
}
