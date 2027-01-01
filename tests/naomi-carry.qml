pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "layout"
import "modules/naomi"

ShellRoot {
    NaomiOverlay {
        id: surface
        preferences: ({naomi_enabled: true, naomi_output: "HEADLESS-1"})
    }
    Timer {
        interval: 650
        running: true
        onTriggered: {
            try {
                gestures.runAll();
                console.log("NAOMI_CARRY_PASS");
                Qt.quit();
            } catch (error) {
                console.error(error, error.stack);
                Qt.exit(1);
            }
        }
    }
    CarrySwing { id: swing }
    HeadStroke { id: stroke }
    TestCase {
        id: gestures
        when: false
        function checkSwing(fps) {
            swing.reset();
            const samples = [];
            for (let frame=0; frame<fps*2; ++frame) {
                const t = frame/fps;
                const speed = t < .3 ? 3 : t < .6 ? -3 : 0;
                swing.advance(speed/fps, 1/fps, t >= .6);
                verify(Math.abs(swing.value) <= 1);
                if ((frame+1) % (fps/10) === 0) samples.push(swing.value);
            }
            verify(samples[0] < -.1 && samples[3] > .1);
            verify(Math.abs(swing.value) < .001);
            return samples;
        }
        function checkStroke(fps) {
            // A quick pass covers enough distance, a slow drift takes enough time.
            // Neither alone should start petting, even after hovering.
            for (const y of [120, 274]) {
                for (const [length, seconds] of [[120, .2], [60, 2]]) {
                    stroke.sample(260, y);
                    for (let i = 1; i <= seconds * fps; ++i) {
                        stroke.sample(260 + length * i / (seconds * fps), y);
                        stroke.advance(1 / fps);
                        compare(stroke.energy, 0);
                    }
                    for (let i = 0; i < fps; ++i) stroke.advance(1 / fps);
                    compare(stroke.intensity, 0);
                    stroke.leave();
                }
                for (let i = 0; i < 2 * fps; ++i) {
                    stroke.sample(320 + 30 * Math.sin(10 * i / fps), y);
                    stroke.advance(1 / fps);
                    if (i < 1.5 * fps) compare(stroke.energy, 0);
                }
                verify(stroke.intensity > .1);
                stroke.leave();
                for (let i = 0; i < 2 * fps; ++i) stroke.advance(1 / fps);
            }
        }
        function runAll() {
            for (const fps of [30, 60, 120, 240]) checkStroke(fps);
            const baseline = checkSwing(30);
            for (const fps of [60, 120, 240]) {
                const run = checkSwing(fps);
                verify(run.every((v,i) => Math.abs(v-baseline[i]) < .00001));
            }
            swing.advance(40, .01, false);
            verify(Math.abs(swing.value) <= 1);
            swing.reset();
            tryVerify(() => surface.entered && !!surface.actor?.ready);
            let actor = surface.actor;
            const input = findChild(surface.contentItem, "naomi-carry");
            verify(!!input && !actor.software);
            const x = Math.round(actor.width / 2), y = Math.round(actor.height * .12);
            const homeX = surface.sw - actor.width, homeY = surface.sh - actor.height;
            function resting(expectedX = homeX) {
                tryVerify(() => !input.busy && !actor.held && actor.swing === 0 && actor.turn === 0);
                compare(input.figureX, expectedX);
                compare(input.figureY, homeY);
                compare(actor.stroke.intensity, 0);
            }
            function dragTo(center, expectedX) {
                const lag = Math.sign(input.figureX + actor.width / 2 - center);
                mousePress(actor, x, y);
                const localX = center - input.grabOrigin.x;
                mouseMove(input, localX, y - 80, 5, Qt.LeftButton);
                tryVerify(() => input.dragging && actor.held && actor.swing * lag > .02);
                tryVerify(() => input.dragging && input.elapsed > .36);
                verify(Math.abs(input.figureX + actor.width / 2 - center) < 1);
                mouseRelease(input, localX, y - 80);
                compare(input.homeX, expectedX);
                resting(expectedX);
            }
            function revolve(direction, expectedX) {
                mousePress(actor, x, y, Qt.RightButton);
                const full = x + direction * actor.height;
                mouseMove(actor, full, y + 48, 5, Qt.RightButton);
                tryVerify(() => Math.abs(actor.turn + direction * 12) < .02);
                // Continue past one full turn. Releasing at 630° must rotate
                // forward by 90°, never unwind the full path back to zero.
                const end = x + direction * Math.round(1.75 * actor.height);
                mouseMove(actor, end, y - 60, 5, Qt.RightButton);
                tryVerify(() => Math.abs(actor.turn + direction * 21) < .05);
                compare(input.figureX, expectedX);
                compare(input.figureY, homeY);
                mouseRelease(actor, end, y - 60, Qt.RightButton);
                verify(Math.abs(actor.turn - direction * 3) < .08);
                tryVerify(() => Math.abs(actor.turn) < 2 && Math.abs(actor.turn) > 0);
                resting(expectedX);
            }
            resting();
            compare(input.figureY + actor.height, surface.sh);
            compare(input.windowY, input.figureY);
            // Right drag turns in place, independent of vertical travel.
            mousePress(actor, x, y, Qt.RightButton);
            mouseMove(actor, x, y + 51, 5, Qt.RightButton);
            verify(input.turning && !actor.held && actor.turn === 0);
            mouseMove(actor, x - 43, y, 5, Qt.RightButton);
            tryVerify(() => actor.turn > .97);
            mouseMove(actor, x + 42, y, 5, Qt.RightButton);
            tryVerify(() => actor.turn < -.97);
            compare(input.figureX, homeX);
            compare(input.figureY, homeY);
            verify(actor.swing === 0 && actor.stroke.intensity === 0 && !actor.cursorHere);
            mouseRelease(actor, x + 42, y, Qt.RightButton);
            verify(!input.turning && actor.turn < 0);
            tryVerify(() => actor.turn > -.8 && actor.turn < 0);
            resting();

            mousePress(actor, x, y, Qt.RightButton);
            mousePress(actor, x, y, Qt.LeftButton);
            verify(input.turning && !actor.held);
            mouseMove(actor, x - 43, y, 5, Qt.LeftButton | Qt.RightButton);
            tryVerify(() => actor.turn > .8);
            verify(input.turning && !input.dragging && !actor.held);
            mouseRelease(actor, x - 43, y, Qt.RightButton);
            mouseRelease(actor, x - 43, y, Qt.LeftButton);
            resting();
            mousePress(actor, x, y);
            mouseMove(actor, x - 2, y, 5, Qt.LeftButton);
            mouseRelease(actor, x - 2, y);
            verify(!input.busy);
            mousePress(actor, x, y);
            mouseMove(actor, x - 49, y - 85, 5, Qt.LeftButton);
            tryVerify(() => actor.held && actor.swing > .02);
            tryVerify(() => input.elapsed > .36);
            verify(Math.abs(input.figureX - homeX + 49) <= 1);
            verify(Math.abs(input.figureY + actor.height * (24/1044) - (homeY + y - 85)) <= 1);
            compare(actor.stroke.intensity, 0);
            // Without a helper Niri's grab still references the layer origin
            // from the initial press. Do not count the window move twice.
            mouseMove(input, homeX + x - 87 - input.grabOrigin.x, y - 106, 5, Qt.LeftButton);
            tryVerify(() => Math.abs(input.figureX - homeX + 87) <= 1);
            verify(Math.abs(input.figureY + actor.height * (24/1044) - (homeY + y - 106)) <= 1);
            const releaseX = input.figureX;
            mouseRelease(actor, x, 7);
            verify(input.returning && actor.held);
            tryVerify(() => input.figureX > releaseX && input.figureX < homeX && !actor.held);
            verify(surface.mask.regions.every(r => r.width === 0));
            resting();

            // Hold low on screen. An absolute sample must win over a delayed
            // motion event from the previous layer-shell origin.
            mousePress(actor, x, 74);
            mouseMove(actor, x - 28, 80, 5, Qt.LeftButton);
            tryVerify(() => actor.held);
            const grip = Qt.point(surface.sw / 2, homeY + 92);
            input.absolute = grip;
            tryVerify(() => input.elapsed > .36);
            const atGrip = () => Math.abs(input.figureX + actor.width / 2 - grip.x) <= 1
                && Math.abs(input.figureY + actor.height * (24/1044) - grip.y) <= 1;
            verify(atGrip());
            compare(input.windowY, homeY);
            mouseMove(actor, x + 12, 35, 5, Qt.LeftButton);
            wait(100);
            verify(atGrip());
            mouseRelease(actor, x, 7);
            input.absolute = Qt.point(-1, -1);
            resting();

            // Release before the hands finish rising, with the garment changed.
            surface.preferences = {naomi_enabled: true, naomi_output: "HEADLESS-1", naomi_outfit: "iris"};
            tryCompare(actor, "garment", "iris");
            mousePress(actor, x, 84);
            mouseMove(actor, x - 30, 36, 5, Qt.LeftButton);
            tryVerify(() => actor.held && input.figureX < homeX);
            verify(input.elapsed < .34);
            mouseRelease(actor, x - 30, 36);
            verify(input.returning);
            resting();

            revolve(-1, homeX);
            const middle = surface.sw / 2;
            dragTo(middle - 1, 0);
            surface.paused = true;
            tryVerify(() => !surface.visible && !surface.actor);
            surface.paused = false;
            tryVerify(() => surface.entered && !!surface.actor?.ready);
            actor = surface.actor;
            // Remapping the layer can lag the loader's cached textures.
            verify(waitForRendering(actor));
            resting(0);
            revolve(1, 0);
            dragTo(middle, 0);
            dragTo(middle + 1, homeX);

            surface.animate = false;
            mousePress(actor, x, y);
            mouseMove(actor, x - 19, y - 20, 5, Qt.LeftButton);
            tryCompare(input, "figureX", homeX - 19);
            verify(!actor.held && actor.swing === 0);
            mouseRelease(actor, x, y);
            resting();

            surface.animate = true;
            mousePress(actor, x, y);
            mouseMove(actor, x - 24, y, 5, Qt.LeftButton);
            tryVerify(() => actor.held);
            surface.paused = true;
            tryVerify(() => !input.busy && !surface.visible);
            compare(input.figureX, homeX);
        }
    }
}
