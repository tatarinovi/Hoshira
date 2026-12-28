pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "layout"

ShellRoot {
    Process {
        id: pointer
        command: ["sh", "-c", 'exec cat > "$HOME/positions"']
        stdinEnabled: true
    }

    NaomiOverlay {
        id: surface
        helper: Quickshell.env("SORAE_TEST_POINTER")
        preferences: ({
            naomi_enabled: true, naomi_tracking: false, naomi_output: "HEADLESS-1",
            naomi_model: "pulse", naomi_scale: 100
        })

        Timer {
            interval: 250
            running: true
            onTriggered: {
                try { test.exercise(); }
                catch (error) { console.error(error, error.stack); Qt.exit(1); }
            }
        }

        TestCase {
            id: test
            when: false

            function save(item, name) {
                let saved;
                const file = Quickshell.env("SORAE_TEST_SHOTS") + "/" + name + ".png";
                verify(item.grabToImage(result => { saved = result.saveToFile(file); }));
                tryVerify(() => saved !== undefined, 3000, file);
                verify(saved, file);
            }

            function selectModel(name, scale) {
                surface.preferences = Object.assign({}, surface.preferences, {
                    naomi_model: name, naomi_scale: scale
                });
            }

            function checkMask() {
                const mask = surface.mask;
                verify(mask && !mask.item && !mask.width && !mask.height && !mask.regions.length,
                    "Область перехвата ввода должна быть полностью пустой");
            }

            function pulseReady() {
                tryVerify(() => surface.visible && surface.actor?.ready && !surface.mist);
                verify(!surface.actor.followPointer && !surface.tracking);
                checkMask();
            }

            function mistReady(scale) {
                tryVerify(() => surface.visible && surface.mist?.ready && !surface.actor);
                const height = Math.round(1080 * 0.29 * scale / 100);
                tryCompare(surface, "width", Math.round(height * 1024 / 1747));
                tryCompare(surface, "height", Math.round(height * 1834 / 1747));
                checkMask();
                return surface.mist;
            }

            function position(figure, x, y) {
                const px = Math.round(1920 - figure.width + x);
                const py = Math.round(1080 - figure.height + y);
                pointer.write(px + " " + py + "\n");
            }

            function checkPointer(figure) {
                const head = figure.head;
                pointer.running = true;
                tryCompare(pointer, "running", true);
                position(figure, head.x, head.y);
                tryCompare(surface, "tracking", true, 2000);
                wait(300);
                compare(figure.affection, 0);
                for (let i = 0; i < 10; ++i) {
                    position(figure, head.x + (i % 2 ? 10 : -10), figure.height * 0.4);
                    wait(35);
                }
                compare(figure.affection, 0);
                for (const button of [Qt.LeftButton, Qt.RightButton]) {
                    mouseClick(figure, head.x, head.y, button);
                    mouseClick(figure, figure.width / 2, figure.height * 0.4, button);
                    wait(180);
                    compare(figure.affection, 0);
                    compare(figure.headphonesProgress, 0);
                    verify(surface.mist === figure && !surface.actor);
                }
                // Штрихи без зажатой кнопки, по актуальному положению макушки.
                let smile = false;
                let blush = false;
                for (let i = 0; i < 150 && figure.affection < 0.95; ++i) {
                    const x = figure.head.x + figure.width * 0.085 * Math.sin(i * 0.26);
                    position(figure, x, figure.head.y);
                    wait(26);
                    if (figure.affection > 0.25 && figure.affection < 0.45) smile = true;
                    if (smile && figure.affection > 0.6 && figure.affection < 0.8) blush = true;
                }
                verify(blush && figure.affection >= 0.9, "Нет постепенной реакции на движение курсора");
                save(figure, "pet");
                // Указатель остаётся над головой. Одно присутствие не поддерживает реакцию.
                tryVerify(() => figure.affection < 0.01, 5500);
                pointer.write("leave\n");
                tryCompare(surface, "tracking", false, 1500);
                pointer.running = false;
            }

            function checkMusic(figure) {
                const start = Date.now();
                surface.musicPlaying = true;
                tryVerify(() => surface.listening && figure.headphonesProgress > 0.4
                    && figure.headphonesProgress < 0.7, 3000);
                save(figure, "lift");
                tryCompare(figure, "headphonesProgress", 1, 3500);
                const elapsed = Date.now() - start;
                verify(elapsed >= 2950 && elapsed <= 4200, "Длительность надевания " + elapsed);
                save(figure, "listening");

                // Короткое прерывание не должно приводить к отложенному снятию.
                surface.musicPlaying = false;
                wait(600);
                surface.musicPlaying = true;
                wait(1450);
                verify(surface.listening && figure.headphonesProgress === 1);

                // Следующий трек запустился во время снятия. Жест должен
                // развернуться без скачка к одному из крайних положений.
                surface.musicPlaying = false;
                tryVerify(() => !surface.listening && figure.headphonesProgress < 0.65, 4300);
                const mid = figure.headphonesProgress;
                verify(mid > 0.35);
                surface.musicPlaying = true;
                compare(figure.headphonesProgress, mid);
                tryVerify(() => figure.headphonesProgress > mid + 0.05 && figure.headphonesProgress < 0.95, 1200);
                tryCompare(figure, "headphonesProgress", 1, 2600);

                const stopped = Date.now();
                surface.musicPlaying = false;
                wait(1500);
                verify(surface.listening && figure.headphonesProgress === 1);
                tryCompare(surface, "listening", false, 850);
                const held = Date.now() - stopped;
                verify(held >= 1670 && held <= 2160, "Задержка перед снятием " + held);
                tryVerify(() => figure.headphonesProgress < 0.8 && figure.headphonesProgress > 0.3, 2400);
                tryCompare(figure, "headphonesProgress", 0, 3600);
                const removed = Date.now() - stopped - held;
                verify(removed >= 2950 && removed <= 4200, "Длительность снятия " + removed);
                console.log("Mist, мс. Надевание", elapsed, "удержание", held, "снятие", removed);
            }

            function checkReduced(figure) {
                surface.animate = false;
                wait(200);
                const still = figure.phase;
                save(figure, "reduced");
                surface.musicPlaying = true;
                tryCompare(figure, "headphonesProgress", 1, 450);
                wait(200);
                save(figure, "reduced-listening");
                compare(figure.phase, still);
                surface.musicPlaying = false;
                tryCompare(surface, "listening", false, 2300);
                tryCompare(figure, "headphonesProgress", 0, 450);
                compare(figure.phase, still);
            }

            function exercise() {
                pulseReady();
                save(surface.actor, "pulse");
                for (const button of [Qt.LeftButton, Qt.RightButton]) {
                    mouseClick(surface.actor, surface.width / 2, surface.height / 2, button);
                    wait(100);
                    verify(!surface.actor.changingPose && surface.actor.pose === 0);
                }
                selectModel("mist", 100);
                const figure = mistReady(100);
                const phase = figure.phase;
                tryVerify(() => figure.phase !== phase, 1500);
                save(figure, "mist");
                checkPointer(figure);
                surface.preferences = Object.assign({}, surface.preferences, {
                    naomi_tracking: true, naomi_glance_seconds: 8
                });
                verify(surface.mist === figure && !surface.actor);
                checkMusic(figure);
                checkReduced(figure);

                surface.preferences = Object.assign({}, surface.preferences, {naomi_tracking: false});
                surface.paused = true;
                tryVerify(() => !surface.visible && !surface.actor && !surface.mist);
                selectModel("mist", 150);
                surface.paused = false;
                const large = mistReady(150);
                save(large, "large");
                surface.animate = true;
                const resumed = large.phase;
                tryVerify(() => large.phase !== resumed, 1500);
                // Плеер общий. Обе модели должны сразу подхватить текущее состояние.
                surface.animate = false;
                surface.musicPlaying = true;
                tryCompare(large, "headphonesProgress", 1, 450);
                selectModel("pulse", 100);
                pulseReady();
                tryCompare(surface.actor, "headphonesProgress", 1, 450);
                selectModel("mist", 100);
                tryCompare(mistReady(100), "headphonesProgress", 1, 450);
                selectModel("pulse", 100);
                pulseReady();
                console.log("NAOMI_MIST_PASS");
                Qt.quit();
            }
        }
    }
}
