pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "design"
import "modules/desktop"

ShellRoot {
    Window {
        id: win
        visible: true
        width: 700
        height: 392
        Rectangle { anchors.fill: parent; color: "#43515e" }
        Grid {
            anchors.centerIn: parent
            columns: 2
            spacing: 20
            Repeater {
                id: cards
                model: [
                    {},
                    {plate_tone:"tint",plate_shape:"round",plate_shadow:"soft",widget_color:"wall"},
                    {plate_tone:"solid",plate_shape:"line",plate_shadow:"hard",widget_color:"#ffb781"},
                    {plate_tone:"clear",plate_shape:"square",plate_shadow:"none",widget_color:"#a5f5ce"}
                ]
                Item {
                    id: holder
                    required property var modelData
                    width: 318
                    height: 164
                    property alias face: card
                    WidgetFace {
                        id: card
                        anchors.fill: parent
                        spec: Object.assign({kind:"clock", opacity:60},holder.modelData)
                        wallAccent: "#ecbcff"
                        coverAccent: "#bdeeff"
                        media: null
                        weather: ({})
                        clock: ({showSeconds:false,date:new Date(2027,0,2), formatTime: () => "17:42"})
                    }
                }
            }
        }
        TestCase {
            id: test
            when: false
            Timer {
                running: true
                interval: 250
                onTriggered: {
                    try { test.check(); }
                    catch (e) { console.error(e.stack); Qt.exit(1); }
                }
            }
            function check() {
                const base = cards.itemAt(0).face, tint = cards.itemAt(1).face;
                const line = cards.itemAt(2).face, clear = cards.itemAt(3).face;
                compare(base.color, Qt.alpha(Tokens.tint, 0.60));
                compare(base.widgetAccent, Tokens.accent);
                compare(base.radius, Math.min(24,Tokens.corner(18)));
                verify(!findChild(base, "widgetOutline"));
                compare(tint.widgetAccent, tint.wallAccent);
                verify(Math.abs(tint.color.a - 0.88) < 0.001);
                compare(line.color, Tokens.panel);
                compare(String(findChild(line, "widgetMain").color), "#ffb781");
                compare(clear.color.a, 0);
                verify(!!findChild(clear, "widgetOutline"));
                verify(tint.radius > base.radius && clear.radius < base.radius);
                let saved = false;
                win.contentItem.grabToImage(r => saved = r.saveToFile(Quickshell.env("HOME") + "/plates.png"));
                tryVerify(() => saved);
                Tokens.prefs = {component_style:"expressive"};
                compare(base.color, Tokens.surface);
                tint.spec = Object.assign({}, tint.spec, {material_background:false});
                compare(tint.color.a, 0);
                verify(!tint.plateEnabled);
                tint.spec = {kind:"scene",face:"city",widget_color:"cover",plate_tone:"solid",opacity:70};
                compare(tint.widgetAccent, tint.coverAccent);
                tint.media = {pauseVisualizers:true,player:null};
                verify(tint.paused && tint.plateEnabled);
                compare(tint.color, Tokens.panel);
                tint.spec = {kind:"visualizer",plate_tone:"solid",opacity:70};
                compare(tint.color.a, 0);
                tint.visible = false;
                verify(!tint.shown);
                wait(80);
                console.log("WIDGET_PLATE_PASS");
                Qt.exit(0);
            }
        }
    }
}
