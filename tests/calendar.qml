import QtQuick
import Quickshell
import QtTest
import "services"
import "modules/island"
import "settings"

ShellRoot {
    CoreLink { id: core }
    Connections { target: core.calendar; function onErrorChanged(){ if (core.calendar.error) console.log("calendar status", core.calendar.error); } }
    Window {
        visible: true
        width: 900
        height: 370
        CalendarControls { id: controls; width: 560; link: core }
        CalendarPane {
            id: pane
            x: 585
            width: 290
            height: 325
            service: core.calendar
            now: {
                const value = new Date();
                value.setHours(11, 30, 0, 0);
                return value;
            }
        }
        Timer { interval: 100; running: true; onTriggered: test.checkCalendar() }
        TestCase {
            id: test
            when: false
            function checkCalendar() {
                tryCompare(core, "ready", true);
                const calendar = core.calendar;
                const first = Quickshell.env("FIRST") === "yes";
                if (first) {
                    compare(calendar.url, "");
                    calendar.sync("https://calendar.invalid/", "demo", "fixture-password");
                }
                tryVerify(() => !calendar.busy && calendar.events.length === 3);
                compare(calendar.url, "https://calendar.invalid/");
                compare(calendar.error, "");
                verify(!!calendar.updated);
                compare(calendar.events.filter(e => e.title === "Встреча").length, 2);
                const date = pane.now;
                const offset = n => new Date(date.getFullYear(), date.getMonth(), date.getDate()+n);
                compare(pane.eventsOn(offset(0)).length, 2);
                compare(pane.eventsOn(offset(1)).length, 1);
                compare(pane.eventsOn(offset(2)).length, 1);
                compare(pane.eventsOn(offset(3)).length, 0);
                pane.openDay(date);
                wait(350);
                verify(pane.details);
                compare(pane.selectedEvents.length, 2);
                verify(!pane.isCurrent(pane.selectedEvents[0]));
                verify(pane.isCurrent(pane.selectedEvents[1]));
                verify(pane.selectedEvents[1].link.endsWith("1234"));
                verify(pane.back());
                verify(!pane.back());
                calendar.sync("https://other.invalid/", "demo", "invalid");
                tryCompare(calendar, "busy", false);
                verify(!!calendar.error);
                compare(calendar.events.length, 3);
                compare(calendar.url, "https://calendar.invalid/");
                if (!first) {
                    calendar.refresh();
                    core.setOption("calendar", null);
                    tryCompare(calendar, "url", "");
                    tryCompare(calendar, "busy", false);
                    wait(150);
                    compare(calendar.events.length, 0);
                    compare(calendar.error, "");
                }
                console.log("CALENDAR_PASS", first ? "initial" : "restored");
                Qt.quit();
            }
        }
    }
}
