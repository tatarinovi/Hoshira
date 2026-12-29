pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "layout"

ShellRoot {
    NaomiOverlay {
        id: surface
        preferences: ({naomi_enabled: true, naomi_output: "HEADLESS-1", naomi_headphones: true, naomi_outfit: "iris"})
        animate: false
        musicPlaying: true
    }
    Timer {
        interval: 300
        running: true
        onTriggered: {
            try {
                test.exercise();
                console.log("NAOMI_LISTENING_PASS");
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
        SignalSpy { id: changes; target: surface.actor; signalName: "listeningChanged" }
        function exercise() {
            tryVerify(() => !!surface.actor?.ready);
            const actor = surface.actor;
            verify(!actor.playing && actor.listening && actor.headphones && actor.outfit === "iris");
            const phase = actor.phase;
            const layers = actor.software ? ["naomi-ears"] : ["naomi-ear_l", "naomi-ear_r"];
            function checkEars(shown) {
                tryVerify(() => actor.ears === shown && layers.every(name => findChild(actor, name)?.visible === shown));
                compare(surface.actor, actor);
                compare(actor.phase, phase);
                actor.stroke.sample(261, 41);
                compare(actor.stroke.inside, shown);
                actor.stroke.leave();
                actor.stroke.sample(320, 60);
                verify(actor.stroke.inside);
                actor.stroke.leave();
            }
            checkEars(true);
            surface.preferences = Object.assign({}, surface.preferences, {naomi_ears: false});
            checkEars(false);
            compare(actor.musicPhase, 1);
            changes.clear();
            surface.musicPlaying = false;
            wait(350);
            verify(actor.listening);
            surface.musicPlaying = true;
            wait(1650);
            compare(changes.count, 0);
            compare(actor.phase, phase);

            // Enabling an accessory during playback must update the static
            // pose immediately, regardless of which binding fires first.
            surface.preferences = Object.assign({}, surface.preferences, {naomi_headphones: false});
            tryVerify(() => !actor.listening && !actor.headphones);
            compare(actor.musicPhase, 0);
            surface.preferences = Object.assign({}, surface.preferences, {naomi_headphones: true, naomi_base: true});
            tryVerify(() => actor.listening && actor.headphones && actor.base);
            checkEars(false);
            compare(actor.musicPhase, 1);
            const pause = Date.now();
            surface.musicPlaying = false;
            tryCompare(actor, "listening", false, 3000);
            verify(Date.now() - pause >= 1700);
            compare(actor.musicPhase, 0);
            checkEars(false);
            surface.preferences = Object.assign({}, surface.preferences, {naomi_ears: true});
            checkEars(true);

            surface.musicPlaying = true;
            tryVerify(() => actor.listening);
            surface.musicPlaying = false;
            verify(actor.listening);
            surface.paused = true;
            tryVerify(() => !surface.actor);
            surface.paused = false;
            tryVerify(() => surface.actor?.ready && !surface.actor.listening && surface.actor.headphones);

            const live = surface.actor;
            if (live.software) return;
            surface.animate = true;
            surface.musicPlaying = true;
            tryVerify(() => live.take > .5 && live.wear < .5);
            tryCompare(live, "musicPhase", 1);
            const stopped = Date.now();
            surface.musicPlaying = false;
            wait(1500);
            verify(live.listening && live.musicPhase === 1);
            tryCompare(live, "listening", false, 900);
            const elapsed = Date.now() - stopped;
            console.log("NAOMI_REMOVAL_DELAY_MS", elapsed);
            verify(elapsed >= 1700 && elapsed <= 2300);
            // Снятие начинается после паузы, затем продолжается движение рук.
            tryVerify(() => live.take > .5 && live.wear > .5);
            tryCompare(live, "musicPhase", 0);
            compare(live.take, 0);
            compare(live.wear, 0);
        }
    }
}
