pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/desktop"

ShellRoot {
    Window {
        id: win
        width: 708
        height: 430
        visible: true
        color: "#151c26"
        readonly property var samples: Array.from({length:31}, (_, i) => ({
            time_ms:i*2000, cpu:i === 9 ? null : 58 + 18*Math.sin(i) + 11*Math.cos(i*3), cpu_temp:49 + i,
            gpu:24 + 23*Math.cos(i/2), gpu_temp:65,
            ram:{used:(10 + i/5)*1073741824,total:32*1073741824},
            swap:{used:Math.round(i/5)*134217728,total:2*1073741824}
        }))
        Grid {
            anchors.centerIn: parent
            columns: 2
            spacing: 12
            Repeater {
                id: cards
                model: ["cpu", "gpu", "ram", "swap", "temp", "dual"]
                Rectangle {
                    required property string modelData
                    width: 330
                    height: 122
                    color: "#263343"
                    radius: 16
                    WidgetGraph {
                        visible: metric !== "dual"
                        metric: parent.modelData
                        anchors.fill: parent
                        anchors.margins: 12
                        samples: win.samples
                    }
                    WidgetPlot {
                        anchors.fill: parent
                        anchors.margins: 12
                        visible: parent.modelData === "dual"
                        values: win.samples.map(p => p.cpu == null ? null : p.cpu / 100)
                        mirrored: win.samples.map(p => p.gpu / 100)
                    }
                }
            }
        }
        TestCase {
            id: test
            when: false
            Timer {
                running: true
                interval: 300
                onTriggered: {
                    try { test.runChecks(); }
                    catch (e) { console.error(e.stack); Qt.exit(1); }
                }
            }
            function runChecks() {
                const cpu = cards.itemAt(0).children[0];
                compare(cpu.readings[9],null);
                compare(cards.itemAt(1).children[0].detail,"65 °C");
                compare(cards.itemAt(2).children[0].reading,"50 %");
                const swap = cards.itemAt(3).children[0];
                compare(swap.reading,"38 %");
                const temp = cards.itemAt(4).children[0];
                compare(temp.reading,"79 °C");
                let saved = false;
                win.contentItem.grabToImage(r => saved = r.saveToFile(Quickshell.env("HOME") + "/graphs.png"));
                tryVerify(() => saved);
                swap.samples = [{swap:{used:0,total:0}}];
                compare(swap.reading,"—");
                temp.samples = [{cpu_temp:108.4}];
                compare(temp.ceiling,110);
                temp.samples = [];
                compare(temp.reading,"—");
                cpu.visible = false;
                compare(cpu.readings.length,0);
                cpu.samples = [{cpu:0}];
                cpu.visible = true;
                compare(cpu.reading,"0 %");
                wait(100);
                console.log("WIDGET_GRAPH_PASS");
                Qt.exit(0);
            }
        }
    }
}
