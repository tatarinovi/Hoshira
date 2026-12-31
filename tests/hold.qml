import QtQuick
import Quickshell
import QtTest
import "modules"
import "design"

ShellRoot {
    Window {
        visible: true
        width: 280
        height: 200
        HoldAction {
            id: hold
            text: "Проверка удержания"
            glyph: "power"
            property int count: 0
            onHeld: count++
        }
        Timer { interval: 100; running: true; onTriggered: test.exercise() }
        TestCase {
            id: test
            when: false
            function exercise() {
                const bar = findChild(hold, "holdProgress");
                compare(bar.y + bar.height, hold.height);
                compare(bar.height, 2);
                mouseClick(hold, 10, 10);
                wait(560);
                compare(hold.count, 0);
                mousePress(hold, 10, 10);
                wait(130);
                mouseMove(hold, 10, 128);
                wait(560);
                mouseRelease(hold, 10, 128);
                compare(hold.count, 0);
                mousePress(hold, 10, 10);
                hold.enabled = false;
                wait(560);
                mouseRelease(hold, 10, 10);
                compare(hold.count, 0);
                hold.enabled = true;
                mousePress(hold, 10, 10);
                wait(1050);
                compare(hold.count, 1);
                mouseRelease(hold, 10, 10);
                compare(hold.count, 1);
                Tokens.prefs = {motion: 0};
                hold.forceActiveFocus(Qt.TabFocusReason);
                keyPress(Qt.Key_Space);
                wait(100);
                verify(hold.down);
                compare(hold.progress, 0);
                keyRelease(Qt.Key_Space);
                wait(550);
                compare(hold.count, 1);
                keyPress(Qt.Key_Space);
                wait(700);
                keyRelease(Qt.Key_Space);
                compare(hold.count, 2);
                console.log("HOLD_PASS");
                Qt.quit();
            }
        }
    }
}
