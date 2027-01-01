pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import QtTest
import "modules/desktop"

ShellRoot {
    Window {
        id: win
        visible: true
        width: 460; height: 250
        color: "#1e2330"
        WidgetNetwork { id: net; anchors.centerIn: parent; width: 300; height: 140; samples: [] }
        TestCase {
            id: test
            when: false
            function exercise() {
                verify(!net.measured);
                net.samples = [{network:null}];
                compare(net.series.rx, []);
                net.samples = [{network:{iface:"eth0",rx:null,tx:null}}];
                compare(net.series.rx, [null]);
                net.samples = [{network:{iface:"eth0",rx:1e9,tx:4}},
                    {network:{iface:"vpn",rx:null,tx:null},time_ms:1000},
                    {network:{iface:"vpn",rx:0,tx:65536},time_ms:3000},
                    {network:{iface:"vpn",rx:131072,tx:32768},time_ms:5000}];
                compare(net.series.rx,[null,0,1]);
                compare(net.series.tx,[null,.5,.25]);
                compare(net.series.times,[1000,3000,5000]);
                verify(net.measured);
                compare(net.iface,"vpn");
                for (const size of [156, 220, 380]) {
                    net.width = size;
                    wait(40);
                    verify(net.height > 2 * net.rowHeight);
                }
                console.log("WIDGET_NETWORK_PASS");
            }
        }
        Timer {
            running: true; interval: 120
            onTriggered: {
                try { test.exercise(); Qt.exit(0); }
                catch (e) { console.error(e.stack); Qt.exit(1); }
            }
        }
    }
}
