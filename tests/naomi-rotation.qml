pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/naomi"

ShellRoot {
    Window {
        id: win
        visible: true
        flags: Qt.FramelessWindowHint
        width: 1440
        height: 540
        color: "#302c42"
        Item {
            id: stage
            width: 840
            height: 522
            anchors.centerIn: parent
            Rectangle { anchors.fill: parent; color: win.color }
            component View: ModularFigure {
                width: 210
                height: 522
                playing: false
                turn: input.turn
            }
            View { id: topView }
            View { id: irisView; x: 210; outfit: "iris"; headphones: true }
            View { id: tankView; x: 420; upper: "tank"; headphones: true; listening: true }
            View { id: baseView; x: 630; base: true }
            CarryGesture {
                id: input
                anchors.fill: tankView
                rightX: 420
                homeY: 0
                windowX: 420
                windowY: 0
                figureWidth: tankView.width
                animated: true
                absolute: Qt.point(-1, -1)
            }
        }
        Timer {
            interval: 500
            running: true
            onTriggered: {
                try {
                    checks.runAll();
                    console.log("NAOMI_ROTATION_PASS");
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
            readonly property var views: [topView, irisView, tankView, baseView]
            function capture(name) {
                wait(35);
                const shot = grabImage(stage);
                shot.save(Quickshell.env("HOSHIRA_TEST_SHOTS") + "/" + name + ".png");
                return shot;
            }
            function difference(a, b, x0, y0, w, h) {
                let total = 0;
                for (let y = y0; y < y0 + h; y += 2)
                    for (let x = x0; x < x0 + w; x += 2)
                        total += Math.abs(a.red(x,y) - b.red(x,y));
                return total * 4 / (w * h);
            }
            // Вблизи профиля бедро продолжает контур корпуса.
            // При разъезде сеток за один ряд появлялась ступенька 6–8 px.
            function hipWidth(shot, view, y) {
                let l = view.x, r = view.x + view.width - 1;
                while (l < r && shot.red(l, y) < 120) ++l;
                while (l < r && shot.red(r, y) < 120) --r;
                return r - l;
            }
            // Между плечом и бедром пояс пересекает вертикаль один раз.
            // Проверяем именно результат в окне, включая зеркальную сторону.
            function checkBelt(shot, direction) {
                let columns = 0;
                for (let i = 4; i <= 20; ++i) {
                    const x = baseView.x + 105 + direction * i;
                    let last = -1, samples = 0;
                    for (let y = 222; y < 273; ++y) {
                        if (shot.red(x, y) >= 165 || shot.blue(x, y) <= shot.green(x, y) + 9)
                            continue;
                        verify(last < 0 || y - last <= 2, "Двойной пояс " + input.turn + " x=" + x);
                        last = y;
                        samples++;
                    }
                    if (samples >= 3) columns++;
                }
                verify(columns >= 8, "Разрыв пояса " + input.turn);
            }
            // Toggling the ears must leave the face, cups and clothes in place
            // without restarting the animation.
            function checkEars(original, name) {
                for (const v of views) v.ears = false;
                const hidden = capture(name + "-no-ears");
                for (const v of views) {
                    verify(difference(original, hidden, v.x + 62, 8, 86, 40) > 1,
                           "Ушки остались на " + name + " " + v.garment);
                    compare(difference(original, hidden, v.x, 54, 210, 468), 0);
                    v.ears = true;
                }
                const restored = capture(name + "-restored");
                compare(difference(original, restored, 0, 0, 840, 522), 0);
            }
            // Поворот не должен сбрасывать движение рук или оставлять
            // вторую кисть у бедра. Проверяем кожу на чашке и внизу.
            function skin(shot, x, y, w, h) {
                let n = 0;
                for (let j = y; j < y + h; ++j)
                    for (let i = baseView.x + x; i < baseView.x + x + w; ++i)
                        if (shot.red(i,j) > 185 && shot.red(i,j) - shot.blue(i,j) > 25)
                            n++;
                return n;
            }
            function checkHands() {
                baseView.still = false;
                baseView.headphones = true;
                for (const side of [1, -1]) {
                    const name = side === 1 ? "right-" : "left-";
                    baseView.turn = side * 1.5;
                    baseView.musicPhase = 0;
                    tryVerify(() => baseView.projected);
                    const rest = capture(name + "neck");
                    baseView.musicPhase = .72;
                    const grip = capture(name + "hands-up");
                    const x = side === 1 ? 78 : 129;
                    verify(skin(grip, x - 14, 62, 27, 27) > 90, "Кисть у чашки " + name);
                    const lowX = side === 1 ? 44 : 149;
                    verify(skin(rest, lowX, 245, 17, 37) - skin(grip, lowX, 245, 17, 37) > 65,
                           "Кисть осталась у бедра " + name);
                    baseView.turn = side * 3;
                    const profile = capture(name + "hold-profile");
                    baseView.musicPhase = 1;
                    const released = capture(name + "let-go");
                    verify(difference(profile, released, baseView.x + 86, 58, 38, 42) > 12,
                           "Рука не отпустила чашку " + name);
                    baseView.musicPhase = .51;
                    baseView.turn = side * 12;
                    tryVerify(() => baseView.projected);
                    const full = capture(name + "hands-lap");
                    baseView.turn = side * 12.001;
                    const next = capture(name + "hands-seam");
                    verify(difference(full, next, baseView.x, 45, 210, 250) < 2,
                           "Рывок у нуля " + name);
                    baseView.musicPhase = 0;
                    baseView.turn = side * 1.5;
                    const returned = capture(name + "hands-rest");
                    compare(difference(rest, returned, baseView.x, 0, 210, 522), 0);
                }
            }
            function runAll() {
                tryVerify(() => views.every(v => v.ready && !v.software && !v.projected));
                const idle = capture("idle");
                const x = 70, y = 70;
                mouseClick(input, x, y, Qt.RightButton);
                verify(!input.busy && !tankView.projected);
                for (const direction of [1, -1]) {
                    const tag = direction > 0 ? "right-" : "left-";
                    mousePress(input, x, y, Qt.RightButton);
                    mouseMove(input, x, y + 45, 5, Qt.RightButton);
                    verify(input.turning && !input.held && input.turn === 0);
                    for (const [name, dx] of [["front-oblique", 33], ["before-side", 82], ["oblique", 98],
                                              ["after-oblique", 114], ["quarter", 130], ["hip", 148], ["back", 261], ["before", 521], ["lap", 522], ["after", 523], ["beyond", 587]]) {
                        mouseMove(input, x + direction * dx, y + 45, 5, Qt.RightButton);
                        tryVerify(() => Math.abs(input.turn - direction * 12 * dx / 522) < .00001);
                        verify(!input.dragging && input.figureX === 420 && input.figureY === 0);
                        verify(views.every(v => v.projected === (dx !== 522)));
                        const shot = capture(tag + name);
                        if (dx < 130) checkBelt(shot, direction);
                        if (dx === 130 || dx === 261 || dx === 522 || dx === 587)
                            checkEars(shot, tag + name);
                        for (const v of views) {
                            const diff = difference(idle, shot, v.x, 0, 210, 522);
                            if (dx === 130) verify(diff > 10, "Не повернулась " + v.garment);
                            if (dx === 148 && v !== irisView) {
                                const y = v === baseView ? 278 : 302;
                                const width = hipWidth(shot, v, y + 1);
                                verify(width > 40 && width - hipWidth(shot, v, y - 1) <= 3,
                                       "Стык бедра " + v.garment + " " + direction);
                            }
                            if (Math.abs(dx - 522) <= 1) verify(diff < 4, "Шов " + v.garment + " " + diff);
                        }
                        if (dx === 587) {
                            // Проверяем сами пиксели век при неподвижном риге.
                            for (const v of views) v.phase = 1.38;
                            const shut = capture(tag + "blink");
                            for (const v of views) {
                                verify(v.blink > .99);
                                const eye = direction > 0 ? 104 : 91;
                                verify(difference(shot, shut, v.x + eye, 62, 15, 11) > 16);
                                v.phase = .63;
                            }
                        }
                    }
                    mouseRelease(input, x + direction * 587, y + 45, Qt.RightButton);
                    verify(!input.turning && Math.abs(input.turn) < 1.51);
                    tryVerify(() => !input.busy && !tankView.projected);
                    capture(tag + "rest");
                }
                checkHands();
            }
        }
    }
}
