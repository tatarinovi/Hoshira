pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "modules/naomi"
import "design"

ShellRoot {
    Window {
        id: win
        visible: true
        flags: Qt.FramelessWindowHint
        width: 1200
        height: 1080
        readonly property string dir: Quickshell.env("HOSHIRA_TEST_SHOTS")
        readonly property bool video: Quickshell.env("HOSHIRA_NAOMI_VIDEO") === "1"
        property int frame: 0
        readonly property var stills: [0, 33, 46, 51, 61, 84, 113, 143, 180, 222, 252, 299, 329]
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "#393449" }
                GradientStop { position: 1; color: "#1e1b2c" }
            }
        }
        Rectangle { x: 560; width: 640; height: 1080; color: "#f0ecf4" }
        Rectangle { x: 560; y: 719; width: 640; height: 361; color: "#ddd8e9" }
        ModularFigure {
            id: actor
            x: 70
            y: 17
            height: 1044
            outfit: "iris"
            width: 420
            phase: 1.86
            playing: false
        }
        // Magnify the same scene graph so the rig and time are shared.
        ShaderEffectSource {
            x: 560
            width: 640
            height: 720
            sourceItem: actor
            sourceRect: Qt.rect(50, -9, 320, 360)
            textureSize: Qt.size(640, 720)
        }
        ShaderEffectSource {
            x: 976
            y: 743
            width: 129
            height: 313
            sourceItem: actor
            mipmap: true
        }
        Column {
            x: 617
            y: 799
            spacing: 12
            Text { font.family: Tokens.uiFont; font.pixelSize: 23; color: "#69617c"; text: "Naomi  /  Standing" }
            Text {
                font.family: Tokens.uiFont
                font.pixelSize: 39
                font.weight: Font.DemiBold
                color: "#30243f"
                text: actor.stroke.close > .94 ? "Покой" :
                    actor.stroke.shy > .32 ? "Смущение" :
                    actor.stroke.intensity > .34 ? "Удовольствие" :
                    actor.stroke.attention > .08 ? "Внимание" :
                    actor.stroke.intensity > .04 ? "Возврат" : "Стоя"
            }
            Item { height: 5; width: 1 }
            Rectangle {
                height: 7; width: 255; radius: 4
                color: "#c3bcd4"
                Rectangle {
                    height: parent.height; radius: 4; width: actor.stroke.intensity * parent.width; color: "#9160aa"
                }
            }
            Text { font.family: Tokens.uiFont; font.pixelSize: 18; color: "#69617c"; text: "Интенсивность поглаживания" }
        }
        Rectangle {
            visible: actor.cursorHere
            x: actor.x + actor.cursor.x - width / 2
            y: actor.y + actor.cursor.y - height / 2
            width: 17; height: 17; radius: 9
            color: "#58fff0ee"; border.color: "#fff4ea"; border.width: 2
        }

        // Simulate raw coordinates only. The production component computes
        // contact, impulse, all expression parameters, and their release.
        function tick(): void {
            const f = ++frame;
            const right = f >= 179 && f < 252;
            const moving = (f >= 25 && f < 127) || right;
            actor.cursorHere = moving || f < 20;
            if (moving) {
                const u = (f - 25) / 30;
                const x = 210 + (right ? 29 : -29) + 36 * Math.cos(u * 10.0);
                actor.cursor = Qt.point(x, 72 + 9 * Math.sin(u * 10.0));
            } else if (f < 20) actor.cursor = Qt.point(210, 50);
            actor.advance(1/30);
            if ((f === 20 && actor.stroke.energy !== 0) ||
                (f === 69 && actor.stroke.energy !== 0) ||
                (f === 80 && actor.stroke.attention < .3) ||
                (f === 100 && (actor.stroke.tilt > -.05 || actor.stroke.close < .4)) ||
                (f === 126 && actor.stroke.close < .95) ||
                (f === 250 && actor.stroke.tilt < .05) ||
                (f === 329 && (actor.stroke.warmth > .01 || Math.abs(actor.stroke.tilt) > .01))) {
                console.error("Stroke timing", f, actor.stroke.energy, actor.stroke.attention, actor.stroke.close);
                Qt.exit(1);
            }
        }
        Timer {
            id: clock
            interval: win.frame ? 18 : 450
            running: true
            onTriggered: {
                if (!actor.ready || actor.software) {
                    console.error("Missing GPU rig"); Qt.exit(1); return;
                }
                win.contentItem.grabToImage(result => {
                    const id = ("00" + win.frame).slice(-3);
                    if (!result.saveToFile(win.dir + "/stroke-" + id + ".png")) {
                        Qt.exit(1); return;
                    }
                    if (win.frame === 329) {
                        console.log("NAOMI_STROKE_PASS");
                        Qt.quit(); return;
                    }
                    do { win.tick(); } while (!win.video && !win.stills.includes(win.frame));
                    clock.restart();
                });
            }
        }
    }
}
