pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/naomi"
import "layout"

ShellRoot {
    NaomiOverlay {
        id: overlay
        preferences: ({naomi_enabled: false})
    }
    Window {
        id: win
        visible: true
        flags: Qt.FramelessWindowHint
        width: 1536
        height: 864
        readonly property bool video: Quickshell.env("HOSHIRA_NAOMI_EDGE_VIDEO") === "1"
        readonly property string dir: Quickshell.env("HOSHIRA_TEST_SHOTS")
        property int frame: 0
        property string optionName: ""
        readonly property var views: [cargo.leftActor, cargo.rightActor, iris.leftActor, iris.rightActor]
        readonly property var shots: ({
            0: "standing", 42: "turn-30", 53: "turn-60", 71: "contact", 84: "lean",
            120: "look", 202: "attention", 277: "idle", 338: "release", 370: "return", 405: "rest"
        })
        Rectangle {
            anchors.fill: parent
            color: "#242033"
            Text {
                x: 52; y: 27
                color: "#fbf5ff"; font.pixelSize: 28; font.bold: true
                text: "NAOMI   /   Edge Lean"
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; y: 30
                color: "#d8c9fc"; font.pixelSize: 23
                text: win.optionName || (win.frame < 25 || win.frame >= 385 ? "Стойка" : win.frame < 71 ? "Поворот и шаг"
                    : win.frame < 84 ? "Опора" : win.frame < 325 ? "У края" : "Возврат")
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 52; y: 30
                color: "#dbd3eb"; font.pixelSize: 21
                text: win.optionName ? "QA" : (win.frame / 30).toFixed(1).replace(".", ",") + " с"
            }
        }
        component Actor: ModularFigure {
            required property bool leftEdge
            width: 280; height: 696
            playing: false; still: false
            lean.bounds: Qt.rect(leftEdge ? 0 : 1160, 264, width, height)
            lean.output: Qt.size(1440, 960)
            lean.focus: win.frame < 127 || win.frame >= 238 ? Qt.rect(390, 10, 660, 303)
                : Qt.rect(520, 510, 400, 360)
        }
        component Label: Text {
            y: 21; font.pixelSize: 18; color: "#514668"
        }
        component Stage: Rectangle {
            id: stage
            required property bool kimono
            property alias leftActor: first
            property alias rightActor: second
            width: 700; height: 754; y: 80
            gradient: Gradient {
                GradientStop { position: 0; color: "#e4dfef" }
                GradientStop { position: 1; color: "#bcb4d3" }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 17; font.pixelSize: 24; font.bold: true; color: "#38304a"
                text: stage.kimono ? "Ирис" : "Карго"
            }
            Label { x: 22; text: "Левый край" }
            Label { anchors.right: parent.right; anchors.rightMargin: 22; text: "Правый край" }
            Rectangle { height: 2; width: parent.width; y: 746; color: "#9589ac" }
            Actor { id: first; y: 54; leftEdge: true; outfit: stage.kimono ? "iris" : "cargo" }
            Actor { id: second; y: 54; x: 420; leftEdge: false; outfit: first.outfit }
        }
        Stage { id: cargo; x: 52; kimono: false }
        Stage { id: iris; x: 784; kimono: true }
        // Имитируем обрезку волос настоящим краем экрана. Ниже шеи
        // оставляем открытый фон для проверки выхода сеток за границу.
        component HairMask: Rectangle { y: 134; height: 148; color: "#242033" }
        HairMask { width: 52 }
        HairMask { x: 752; width: 32 }
        HairMask { x: 1484; width: 52 }
        Rectangle { y: 858; height: 6; width: win.width * win.frame / 405; color: "#b69bea" }
        Timer {
            interval: 500
            running: true
            onTriggered: {
                try {
                    checks.runAll();
                    console.log("NAOMI_EDGE_PASS");
                    Qt.quit();
                } catch (error) {
                    console.error(error, error.stack);
                    Qt.exit(1);
                }
            }
        }
        TestCase {
            id: checks
            when: false
            function capture(name) {
                wait(24);
                const shot = grabImage(win.contentItem);
                if (name) shot.save(win.dir + "/edge-" + name + ".png");
                if (win.video && win.frame <= 405)
                    shot.save(Quickshell.env("HOME") + "/frames/" + ("00" + win.frame).slice(-3) + ".png");
                return shot;
            }
            function checkBounds(shot) {
                // Подошва опорной ноги должна доходить до линии пола
                // с погрешностью в два пикселя при масштабе 2/3.
                for (const origin of [52, 472, 784, 1204]) {
                    let grounded = false;
                    for (let x = origin; x < origin + 280; ++x)
                        if (shot.red(x,824) < 140 || shot.red(x,825) < 140) { grounded = true; break; }
                    if (!grounded) fail("Нет опоры на кадре " + win.frame + " у " + origin);
                }
                for (const x of [51, 752, 783, 1484])
                    for (let y = 282; y < 829; y += 2)
                        if (shot.red(x,y) !== 36) fail("Пересечение края " + x + " на кадре " + win.frame);
            }
            function compareSoles(a, b) {
                for (let y = 774; y < 828; y += 2)
                    for (let x = 52; x < 1484; x += 2)
                        if (a.red(x,y) !== b.red(x,y)) fail("Смещение подошвы в опоре");
            }
            function checkCycle() {
                let anchor;
                for (win.frame = 0; win.frame <= 405; ++win.frame) {
                    for (const v of win.views) {
                        const l = v.lean;
                        if (win.frame === 25) verify(l.begin(8));
                        const before = [l.foot(true), l.foot(false)];
                        l.addressed = v === cargo.leftActor || v === cargo.rightActor
                            ? win.frame >= 168 && win.frame < 215 : false;
                        v.cursorHere = v.outfit === "iris" && win.frame >= 108 && win.frame < 208;
                        if (v.cursorHere) v.cursor = Qt.point((210 + l.headX + 36 * Math.sin(win.frame / 4)) * 2/3, 72);
                        if (win.frame > 0) v.advance(1/30);
                        if (win.frame === 42 || win.frame === 53)
                            verify(Math.abs(Math.abs(v.angle) - (win.frame === 42 ? 1 : 2)) < .09);
                        if (!l.active) continue;
                        compare(l.side, v.leftEdge ? 1 : -1);
                        const after = [l.foot(true), l.foot(false)];
                        verify(after[0].y === 0 || after[1].y === 0);
                        for (let i = 0; i < 2; ++i)
                            if (!before[i].y && !after[i].y) compare(before[i].x, after[i].x);
                        // К контакту движение уже распределено между тазом,
                        // плечами и коленом. Шея не выдвигается ради причёски.
                        verify(Math.abs(l.headX + l.side * l.shoulder) <= 10.01);
                        if (v.outfit === "iris") verify(Math.abs(l.shoulder - l.hip) < 40);
                        if (win.frame === 53) verify(Math.abs(l.headTurn) > Math.abs(v.angle) && l.drift*l.side > 0);
                        if (win.frame === 71) verify(l.relax > .60 && l.relax < .80);
                        if (win.frame === 84) verify(l.relax > .999 && v.projected);
                        if (win.frame === 120) verify(l.pitch < -.03);
                        if (win.frame === 151) verify(l.pitch > .018);
                        if (win.frame === 202) {
                            verify(l.attention > .9 && Math.abs(l.headTurn) < 1.8);
                            compare(Math.abs(v.angle), 3);
                            if (v.outfit === "iris") verify(v.stroke.close > .85);
                        }
                    }
                    const name = win.shots[win.frame];
                    if (!name && !win.video) continue;
                    const image = capture(name);
                    checkBounds(image);
                    if (win.frame === 84) anchor = image;
                    if (win.frame > 84 && win.frame <= 324) compareSoles(anchor, image);
                }
                verify(win.views.every(v => !v.lean.active && !v.projected && v.angle === 0));
            }
            function checkHeadChange(a,b,y0,y1) {
                for (const origin of [52,472,784,1204]) {
                    let changed = 0;
                    for (let y = y0; y < y1; y += 2)
                        for (let x = origin; x < origin + 280; x += 2)
                            if (Math.abs(a.red(x,y)-b.red(x,y)) > 15) ++changed;
                    verify(changed > 12, "Не изменился слой головы у " + origin);
                }
            }
            function checkOptions() {
                for (const v of win.views) {
                    v.ears = false;
                    verify(v.lean.begin(10));
                    for (let i = 0; i < 56; ++i) v.advance(1/30);
                }
                const plain = capture("");
                for (const v of win.views) {
                    v.headphones = true;
                    v.listening = !v.leftEdge;
                    v.musicPhase = v.listening ? 1 : 0;
                }
                win.optionName = "Наушники без ушек";
                const headphones = capture("headphones");
                checkHeadChange(plain, headphones, 165, 341);
                for (const v of win.views) v.ears = true;
                const ears = capture("");
                checkHeadChange(headphones, ears, 136, 202);
                compareSoles(headphones, ears);
                for (const v of win.views) {
                    v.phase = 1.38;
                    verify(v.blink > .99);
                }
                win.optionName = "Моргание";
                capture("blink");
                for (const v of win.views) {
                    v.listening = !v.listening;
                    for (let i = 0; i < 102; ++i) v.advance(1/30);
                    verify(!v.lean.active && !v.projected);
                    compare(v.musicPhase, v.listening ? 1 : 0);
                }
                win.optionName = "Смена положения наушников";
                capture("changed");
            }
            function checkOverlay() {
                overlay.preferences = {naomi_enabled: true, naomi_output: "HEADLESS-1", naomi_scale: 125};
                tryVerify(() => overlay.actor?.ready && overlay.lean?.available);
                const v = overlay.actor, l = v.lean, grip = findChild(overlay.contentItem, "naomi-carry");
                for (const left of [false,true]) {
                    grip.dockLeft = left;
                    verify(l.begin(10));
                    tryVerify(() => l.relax === 1);
                    // qmllint disable missing-property
                    const head = overlay.mask.regions[0];
                    // qmllint enable missing-property
                    const x = (210 + l.headX) * v.height / 1044, y = v.height * .12;
                    const local = v.mapToItem(overlay.contentItem, x, y);
                    verify(head.x <= local.x && head.x + head.width >= local.x);
                    const button = left ? Qt.LeftButton : Qt.RightButton;
                    mousePress(v,x,y,button);
                    mouseMove(v,x + (left ? 55 : -55),y,20,button);
                    if (left && l.active) verify(!grip.held && v.rise === 0);
                    tryVerify(() => !l.active && (left ? grip.dragging && grip.held : grip.turn !== 0));
                    verify(!l.begin(5));
                    mouseRelease(v,x,y,button);
                    tryVerify(() => !grip.busy);
                }
                overlay.animate = false;
                verify(!l.begin(5));
                overlay.paused = true;
                tryVerify(() => !overlay.actor);
            }
            function runAll() {
                tryVerify(() => win.views.every(v => v.ready && !v.software));
                const l = cargo.leftActor.lean;
                l.bounds = Qt.rect(320, 264, 280, 696);
                verify(!l.begin(8));
                l.bounds = Qt.rect(0, 265, 280, 696);
                verify(!l.begin(8));
                l.bounds = Qt.rect(0, 264, 280, 696);
                verify(l.available && l.nextTry >= 50);
                for (let i = 0; i < 490; ++i) l.advance(.1);
                verify(!l.active);
                l.blocked = true;
                l.advance(.1);
                verify(l.quiet === 0 && !l.begin(8));
                l.blocked = false;
                checkCycle();
                checkOptions();
                checkOverlay();
            }
        }
    }
}
