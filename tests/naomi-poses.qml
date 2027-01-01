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
        width: 1824
        height: 720
        Rectangle { anchors.fill: parent; color: "#252435" }
        // Четыре одинаковых холста с полями для подъёма рук.
        component View: ModularFigure {
            width: 280
            height: 696
            y: 12
            playing: false
            still: false
        }
        View { id: baseView; x: 88; base: true }
        View { id: topView; x: 544; upper: "top" }
        View { id: tankView; x: 1000; upper: "tank" }
        View { id: irisView; x: 1456; outfit: "iris" }
        Timer {
            interval: 500
            running: true
            onTriggered: {
                try {
                    poses.exercise();
                    console.log("NAOMI_POSES_PASS");
                    Qt.quit();
                } catch (error) {
                    console.error(error, error.stack);
                    Qt.exit(1);
                }
            }
        }
        TestCase {
            id: poses
            when: false
            readonly property var views: [baseView, topView, tankView, irisView]
            function capture(name) {
                wait(60);
                const shot = grabImage(win.contentItem);
                shot.save(Quickshell.env("HOSHIRA_TEST_SHOTS") + "/pose-" + name + ".png");
                return shot;
            }
            // Прямоугольники заданы в исходных координатах 420 × 1044.
            // Измеряем итоговое изображение, включая перекрытия слоёв.
            function count(view, box, predicate) {
                let hits = 0;
                for (let y = box[1]; y < box[3]; y += 3)
                    for (let x = box[0]; x < box[2]; x += 3)
                        if (predicate(Math.round(view.x + x * 2 / 3), Math.round(view.y + y * 2 / 3)))
                            ++hits;
                return hits;
            }
            function skin(shot, view, box) {
                return count(view, box, (x, y) => shot.red(x, y) > 180 && shot.red(x, y) - shot.blue(x, y) > 25);
            }
            function changed(before, after, view, box) {
                return count(view, box, (x, y) => Math.abs(before.red(x, y) - after.red(x, y)) > 8);
            }
            function turnedHeadset(direction) {
                const side = direction > 0 ? "right" : "left";
                for (const v of views) {
                    v.turn = direction * 1.5;
                    v.headphones = false;
                }
                const plain = capture(side + "-plain");
                for (const v of views) {
                    v.headphones = true;
                    v.listening = true;
                    v.advance(.51 * 1.46);
                    v.phase = .63;
                }
                const halfway = capture(side + "-lifting");
                // На половине пути ближняя чашка у челюсти. На виске
                // и воротнике не должно остаться её полупрозрачных копий.
                for (const v of views) {
                    const ear = 210 - direction * 51;
                    const jaw = 210 - direction * 39;
                    verify(changed(plain, halfway, v, [ear - 18, 120, ear + 18, 157]) === 0, v.garment + " temple " + side);
                    verify(changed(plain, halfway, v, [190, 245, 230, 275]) === 0, v.garment + " collar " + side);
                    verify(changed(plain, halfway, v, [jaw - 16, 183, jaw + 16, 217]) > 60, v.garment + " jaw " + side);
                    v.turn = direction * 12;
                    verify(v.projected);
                    v.listening = false;
                    v.advance(.51 * 1.46);
                    compare(v.musicPhase, 0);
                    v.phase = .63;
                    v.turn = 0;
                }
            }
            function exercise() {
                tryVerify(() => views.every(v => v.ready && !v.software));
                const idle = capture("idle");
                for (const v of views) v.phase = 1.38;
                const blink = capture("blink");
                for (const v of views) {
                    verify(v.blink > .99);
                    for (const x of [169, 218])
                        verify(changed(idle, blink, v, [x, 124, x + 32, 145]) > 15, v.garment + " blink");
                    v.phase = 3.57;
                }
                const breath = capture("breath");
                for (const v of views) {
                    verify(changed(idle, breath, v, [100, 207, 320, 355]) > 60, v.garment + " breath");
                    compare(changed(idle, breath, v, [80, 907, 340, 1044]), 0);
                    v.phase = .63;
                }

                for (const angle of [7.5, 22.5, 45, 67.5, 90, 112.5, 135, 157.5, 180,
                                     202.5, 225, 247.5, 270, 292.5, 315, 337.5, 352.5, 360, -90, -180, -360]) {
                    for (const v of views) v.turn = angle / 30;
                    const shot = capture("turn-" + (angle < 0 ? "minus-" : "") + Math.abs(angle));
                    if (angle === 90 || angle === 270 || angle === -90) {
                        for (const v of views) {
                            const left = skin(shot, v, [120, 113, 210, 179]);
                            const right = skin(shot, v, [210, 113, 300, 179]);
                            verify((angle === 90 ? right - left : left - right) > 40,
                                v.garment + " profile " + angle + " " + left + "/" + right);
                        }
                    }
                }
                for (const v of views) {
                    v.turn = 1.5;
                    v.phase = 1.38;
                }
                capture("turned-blink");
                for (const v of views) {
                    v.turn = 0;
                    v.phase = .63;
                    v.held = true;
                    for (let i = 0; i < 6; ++i) v.advance(1 / 30);
                }
                const rising = capture("rising");
                for (const v of views) {
                    // На шестом кадре раньше проступали сразу два силуэта.
                    // В области каждой кисти должна быть непрозрачная ладонь.
                    for (const x of [-30, 382])
                        verify(skin(rising, v, [x, 69, x + 69, 112]) > 40, v.garment + " rising " + x);
                    for (let i = 0; i < 6; ++i) v.advance(1 / 30);
                }
                const grip = capture("grip");
                for (const v of views) {
                    for (const x of [171, 213])
                        verify(skin(grip, v, [x, 6, x + 36, 45]) > 45, v.garment + " grip " + x);
                    // Край поднятого плеча плавно уходит к корпусу. Проверяем
                    // покрытие внутри плеча и отсутствие выступа снаружи.
                    if (v.garment !== "iris") {
                        for (const x of [135, 270])
                            verify(skin(grip, v, [x, 245, x + 15, 260]) > 18, v.garment + " shoulder " + x);
                        for (const x of [105, 288])
                            verify(skin(grip, v, [x, 277, x + 27, 291]) < 4, v.garment + " edge " + x);
                    }
                    v.held = false;
                    for (let i = 0; i < 7; ++i) v.advance(1 / 30);
                }
                capture("lowering");
                for (const v of views) {
                    for (let i = 0; i < 8; ++i) v.advance(1 / 30);
                    v.phase = .63;
                }
                capture("released");

                for (const side of [-1, 1]) {
                    for (const v of views) {
                        for (let i = 0; i < 108; ++i) {
                            v.stroke.sample(320 + side * 30 + 36 * Math.cos(i / 3), 78 + 9 * Math.sin(i / 3));
                            v.stroke.advance(1 / 30);
                        }
                        const s = v.stroke;
                        verify(s.tilt * side > .05 && s.reach * side > .1 && s.lift > .7 &&
                            s.close > .95 && s.hug > .95 && s.drape > .9 && s.ears > .95 && s.farEar > .95,
                            v.garment + " stroke " + side);
                    }
                    const pet = capture(side < 0 ? "left" : "right");
                    for (const v of views) {
                        for (const x of [12, 275])
                            verify(changed(idle, pet, v, [x, 345, x + 133, 566]) > 55, v.garment + " arm " + x);
                        compare(changed(idle, pet, v, [80, 907, 340, 1044]), 0);
                        v.stroke.leave();
                        for (let i = 0; i < 120; ++i) v.stroke.advance(1 / 30);
                    }
                }
                capture("relaxed");

                for (const v of views) {
                    v.headphones = true;
                    v.listening = true;
                }
                const neck = capture("neck");
                for (const v of views)
                    for (let i = 0; i < 22; ++i) v.advance(1 / 30);
                const taking = capture("taking");
                for (const v of views) {
                    for (const x of [119, 252])
                        verify(skin(taking, v, [x, 173, x + 50, 245]) > 60, v.garment + " cup " + x);
                    for (let i = 0; i < 22; ++i) v.advance(1 / 30);
                    v.phase = .63;
                }
                const worn = capture("worn");
                for (const v of views) {
                    compare(v.musicPhase, 1);
                    for (const x of [88, 274])
                        verify(changed(neck, worn, v, [x, 101, x + 58, 192]) > 40, v.garment + " worn " + x);
                    v.turn = 3;
                }
                capture("worn-profile");
                for (const v of views) {
                    v.turn = 0;
                    v.listening = false;
                    for (let i = 0; i < 44; ++i) v.advance(1 / 30);
                    compare(v.musicPhase, 0);
                    v.phase = .63;
                }
                capture("removed");
                turnedHeadset(1);
                turnedHeadset(-1);
            }
        }
    }
}
