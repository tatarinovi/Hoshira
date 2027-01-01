pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "design"
import "modules/desktop"

ShellRoot {
    Window {
        id: win
        width: 744
        height: 776
        visible: true
        color: "#151c26"
        property var samples: Array.from({length:31}, (_, i) => ({
            time_ms:i*2000, cpu:i === 14 ? null : 58 + 18*Math.sin(i) + 11*Math.cos(i*3),
            network: {iface:"eth0", rx:i === 14 ? null : 56000 + 15000*Math.sin(i),
                      tx:i === 14 ? null : 22000 + 12000*Math.cos(i)}
        }))
        Grid {
            anchors.centerIn: parent
            columns: 2
            spacing: 12
            Repeater {
                id: cards
                model: 10
                Rectangle {
                    required property int index
                    readonly property int row: Math.floor(index / 2)
                    readonly property var spec: ({
                        graph_style: ["line", "bars", "blocks", "wave", "dots"][row],
                        graph_animation: ["scroll", "rise", "flicker", "none", "scroll"][row]
                    })
                    width: 348
                    height: 138
                    color: "#263343"
                    radius: 16
                    WidgetGraph {
                        visible: parent.index % 2 === 0
                        metric: "cpu"
                        spec: parent.spec
                        accent: "#99e2cb"
                        anchors.fill: parent
                        anchors.margins: 12
                        samples: win.samples
                    }
                    WidgetNetwork {
                        visible: parent.index % 2 === 1
                        spec: parent.spec
                        anchors.fill: parent
                        anchors.margins: 12
                        samples: win.samples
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
                const plots = [];
                for (let i = 0; i < 10; ++i) {
                    const card = cards.itemAt(i);
                    const plot = findChild(card.children[i % 2], "widgetPlot");
                    compare(plot.shape, card.spec.graph_style);
                    compare(plot.motion, card.spec.graph_animation);
                    compare(plot.phase, 1);
                    compare(plot.values[14], null);
                    plots.push(plot);
                }
                let saved = false;
                win.contentItem.grabToImage(r => saved = r.saveToFile(Quickshell.env("HOME") + "/graphs.png"));
                tryVerify(() => saved);
                function append(t) {
                    win.samples = win.samples.slice(1).concat({time_ms:t, cpu:20, network:{iface:"eth0",rx:42,tx:777}});
                    wait(60);
                }
                append(62000);
                for (const plot of plots) compare(plot.phase < 1, plot.canAnimate);
                cards.itemAt(0).visible = false;
                compare(plots[0].phase, 1);
                append(64000);
                cards.itemAt(0).visible = true;
                wait(60);
                compare(plots[0].phase, 1);
                Tokens.prefs = {motion:0};
                append(66000);
                for (const plot of plots) compare(plot.phase, 1);
                Tokens.prefs = {};
                append(74000);
                for (const plot of plots) compare(plot.phase, 1);
                append(76000);
                wait(Tokens.effectSlow + 100);
                for (const plot of plots) compare(plot.phase, 1);
                win.samples = win.samples.slice();
                wait(60);
                for (const plot of plots) compare(plot.phase, 1);
                let paints = 0;
                for (const plot of plots) plot.paint.connect(() => ++paints);
                wait(200);
                compare(paints, 0);
                console.log("WIDGET_PLOT_PASS");
                Qt.exit(0);
            }
        }
    }
}
