pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import QtTest
import "modules/naomi"
import "assets/naomi/modular/RigData.js" as Rig

ShellRoot {
    Window {
        id: win
        visible: true
        flags: Qt.FramelessWindowHint
        color: "black"
        width: 1280
        height: 620

        component View: ModularFigure {
            width: 420
            height: 1044
            y: 6
            outfit: "iris"
            headphones: true
            playing: false
            still: false
        }
        View { id: actor; x: 110 }
        View {
            id: cloth
            x: 750
            phase: actor.phase
            musicPhase: actor.musicPhase
        }
        Timer {
            interval: 300
            running: true
            onTriggered: {
                try {
                    test.exercise();
                    console.log("NAOMI_SLEEVES_PASS");
                    Qt.quit();
                } catch (error) {
                    console.error(error, error.stack);
                    Qt.exit(1);
                }
            }
        }
        TestCase {
            id: test
            when: false

            function check(condition, reason) {
                if (!condition) throw new Error(reason);
            }
            function checkSide(shot, right, frame) {
                const x = i => right ? 639 - i : i;
                const label = "Кадр " + frame + (right ? " справа" : " слева");
                // Справа от фигуры тот же риг без рук и корпуса. Проверяем
                // запас до рамки и непрерывность подкладки под кантом.
                let outer = 220, bottom = 0;
                for (let y = 250; y < 550; y += 3) {
                    check(shot.red(640 + x(110), y) < 12, label + " — выход за рамку");
                    for (let i = 113; i < outer; i += 3) {
                        if (shot.red(640 + x(i), y) > 30) outer = i;
                    }
                }
                check(outer < 171, label + " — заужен рукав");
                for (let y = 540; y >= 295; --y) {
                    if (shot.red(640 + x(outer + 22), y) > 35) {
                        bottom = y;
                        break;
                    }
                }
                check(bottom > 350, label + " — не найден край рукава");
                let hem = 0;
                for (let dy = 1; dy <= 52; ++dy) {
                    const r = shot.red(640 + x(outer + 22), bottom - dy);
                    check(r > 12, label + " — разрыв ткани");
                    if (!hem && r > 145) hem = dy;
                }
                check(hem >= 14, label + " — пропала подкладка или кант");

                if (actor.take >= .45) {
                    for (let y = 278; y < 335; y += 3)
                        for (let i = 214; i <= 233; i += 2)
                            check(shot.red(x(i), y) > 10, label + " — разрыв у плеча");
                }
                if (actor.contact > 0 && actor.contact < 1) {
                    // В момент смены хвата сквозь ладонь не виден пояс.
                    let palm = 0;
                    for (let y = 340; y < 460; ++y)
                        if (shot.red(x(262), y) > 230) ++palm;
                    check(palm >= 15, label + " — просвечивает кисть");
                }
                if (frame === 0) {
                    // Наружный шов выше лепестков. Светлая полоса фона
                    // исходного листа заметна даже в исходной стойке.
                    for (let y = 318; y < 370; y += 3) {
                        let i = 120;
                        while (i < 218 && shot.red(640 + x(i), y) < 22) ++i;
                        for (let j = i; j < i + 4; ++j)
                            check(shot.red(640 + x(j), y) < 120, label + " — фон на шве");
                    }
                }
                if (actor.take < .07 || actor.take > .34) return;

                // До разворота локтя начало предплечья должно касаться
                // светлого канта и не заходить поперёк вышивки.
                let contact = 0;
                for (let i = 153; i < 238; i += 3) {
                    const col = x(i);
                    for (let y = 325; y < 500; y += 2) {
                        const red = shot.red(col, y);
                        if (red < 155 || red - shot.blue(col, y) < 25) continue;
                        for (let t = y - 9; t <= y; ++t) {
                            if (shot.red(640 + col, t) > 145) {
                                ++contact;
                                break;
                            }
                        }
                        break;
                    }
                }
                check(contact >= 6, label + " — срез у канта, совпадений " + contact);
            }
            function exercise() {
                tryVerify(() => actor.ready && cloth.ready);
                check(!actor.software, "Нужен графический рендер");
                for (const part of Rig.parts)
                    if (!part.id.startsWith("sleeve_")) findChild(cloth, "naomi-" + part.id).visible = false;
                const steps = 88;
                for (let frame = 0; frame <= 2 * steps; ++frame) {
                    if (frame) {
                        actor.listening = frame <= steps;
                        actor.advance(1.46 / steps);
                    }
                    const shot = grabImage(win.contentItem);
                    checkSide(shot, false, frame);
                    checkSide(shot, true, frame);
                    if (frame === steps) check(actor.musicPhase > .999, "Наушники не надеты");
                }
                check(actor.musicPhase < .001, "Наушники не сняты");
            }
        }
    }
}
