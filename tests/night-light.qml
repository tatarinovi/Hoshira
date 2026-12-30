import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"
import "design"

ShellRoot {
    CoreLink { id: core }
    ConfigObserver { id: other }
    Window {
        visible: true
        width: 520
        height: 840
        Rectangle { anchors.fill: parent; color: Tokens.panel }
        NightLight {
            id: page
            x: 10; y: 10
            width: parent.width - 20
            link: core
        }
        Timer {
            interval: 100; running: true
            onTriggered: {
                try { test.exercise(); }
                catch (e) { console.error(e.message, e.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function exercise() {
                tryVerify(() => core.ready && other.ready);
                const toggle = findChild(page, "night-toggle");
                const slider = findChild(page, "night-temperature");
                const schedule = findChild(page, "night-schedule");
                const resume = findChild(page, "night-resume");
                compare(toggle.checkedState, false);
                compare(slider.value, 4500);
                findChild(page, "night-5600").click();
                tryCompare(slider, "value", 5600);
                tryVerify(() => other.preferences.night_kelvin === 5600);
                compare(toggle.checkedState, false);

                // Во время жеста изменяется только предпросмотр.
                mousePress(slider, slider.width * slider.visualPosition, slider.height / 2);
                mouseMove(slider, 0, slider.height / 2, 50);
                tryCompare(slider, "value", 2500);
                wait(70);
                compare(other.preferences.night_kelvin, 5600);
                mouseRelease(slider, 0, slider.height / 2);
                tryVerify(() => other.preferences.night_kelvin === 2500);

                findChild(page, "night-mono").click();
                tryCompare(slider, "visible", false);
                compare(toggle.checkedState, false);
                findChild(page, "night-warm").click();
                tryCompare(slider, "visible", true);
                compare(slider.value, 2500);

                // Без Wayland намерение сохраняется, но применение не подтверждено.
                toggle.click();
                tryVerify(() => toggle.checkedState && !!core.nightLight.error);
                compare(core.nightLight.applied, false);
                toggle.click();
                tryVerify(() => !toggle.checkedState && !core.nightLight.error);

                schedule.click();
                tryCompare(schedule, "checkedState", true);
                const start = findChild(page, "night_start");
                start.text = "07:00";
                start.editingFinished();
                compare(start.text, "20:00");
                start.text = "23:45";
                start.editingFinished();
                tryVerify(() => other.preferences.night_start === 1425 && start.text === "23:45");
                const wasActive = toggle.checkedState;
                toggle.click();
                tryCompare(resume, "visible", true);
                compare(toggle.checkedState, !wasActive);
                compare(other.preferences.night_mode, "schedule");
                resume.click();
                tryCompare(resume, "visible", false);
                compare(toggle.checkedState, wasActive);
                schedule.click();
                tryVerify(() => !toggle.checkedState && other.preferences.night_mode === "off");
                console.log("NIGHT_LIGHT_PASS");
                Qt.quit();
            }
        }
    }
}
