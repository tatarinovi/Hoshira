pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../ui/services"

TestCase {
    id: test
    name: "NaomiAside"
    NaomiAside { id: aside; allowed: true }
    SignalSpy { id: changes; target: aside.cooldown; signalName: "runningChanged" }

    function test_reactions() {
        compare(aside.cooldown.interval, 300000);
        aside.initiativeAllowed = false;
        aside.offer("aside.ready", 0);
        compare(aside.text, "");
        for (const key of ["head.stroked", "outfit.changed", "accessory.changed", "carry.started"]) {
            for (let i = 0; i < 15; ++i) {
                const previous = aside.text;
                aside.offer(key, 1);
                verify(aside.text !== "" && aside.text !== previous);
            }
        }
        compare(changes.count, 0);
        compare(aside.recent.length, 0);
        aside.initiativeAllowed = true;
        aside.text = "";
        aside.offer("aside.ready", 0);
        verify(aside.text !== "" && aside.cooldown.running);
        compare(changes.count, 1);
        const initial = aside.text;
        aside.offer("head.stroked", 1);
        verify(aside.text && aside.text !== initial);
        compare(changes.count, 1);
        compare(aside.recent.length, 1);
        const clock = "time." + aside.period(new Date().getHours());
        aside.text = "";
        aside.offer(clock, 0);
        compare(aside.text, "");
        aside.cooldown.stop();
        wait(30);
        compare(aside.text, "");
        aside.offer(clock, 0);
        verify(aside.text !== "" && aside.cooldown.running);
        aside.allowed = false;
        aside.offer("carry.started", 0);
        compare(aside.text, "");
        verify(aside.cooldown.running);
    }
}
