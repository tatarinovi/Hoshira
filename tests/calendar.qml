import QtQuick
import Quickshell
import QtTest
import "services"
import "design"
import "modules/island"
import "settings"

ShellRoot {
    CoreLink { id: core }
    Connections { target: core.calendar; function onErrorChanged(){ if (core.calendar.error) console.log("calendar status", core.calendar.error); } }
    Window {
        visible: true
        width: 1280
        height: 370
        CalendarControls { id: controls; width: 560; link: core }
        CalendarPane {
            id: pane
            property bool requested: false
            onRequestConnection: requested = true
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
        AgendaWeek {
            id: week
            calendar: pane
            x: 900
            width: 355
            onOpenDate: day => pane.selectDay(day)
        }
        MeetingCard {
            id: meeting
            calendar: pane
            x: 900
            y: 120
            width: 355
            onOpenDate: day => pane.selectDay(day)
        }
        Timer { interval: 100; running: true; onTriggered: test.checkCalendar() }
        TestCase {
            id: test
            when: false
            function checkWeek() {
                const current = pane.now;
                const previous = pane.service;
                const day = new Date(2026, 11, 31, 23, 55);
                const time = delta => new Date(day.getTime() + delta * 60000);
                const dateEvent = {title: "Выходной", start: "2026-12-31", end: "2027-01-02", allDay: true};
                const soon = {title: "Встреча", start: time(10), end: time(40), link: "https://meet.invalid/1"};
                pane.now = time(-1);
                pane.service = {events: [dateEvent, soon]};
                compare(pane.meeting, null);
                pane.now = day;
                compare(pane.meeting.event.title, "Встреча");
                compare(meeting.minutes, 10);
                Tokens.prefs = {island:{meeting_minutes:5}};
                compare(pane.meeting, null);
                Tokens.prefs = {island:{meeting_minutes:15}};
                compare(pane.meeting.event.title, "Встреча");
                Tokens.prefs = {island:{meeting_minutes:60}};
                pane.now = time(-11);
                compare(meeting.countdownText, "Через 21 минуту");
                pane.now = time(-12);
                compare(meeting.countdownText, "Через 22 минуты");
                pane.now = time(-2);
                compare(meeting.countdownText, "Через 12 минут");
                pane.now = day;
                Tokens.prefs = {island:{meeting_minutes:0}};
                compare(pane.meeting, null);
                Tokens.prefs = {};
                verify(findChild(meeting, "calendarJoin").visible);
                const friday = findChild(week, "calendarWeekDay4");
                compare(friday.events, 2);
                verify(friday.dayOff);
                mouseClick(friday);
                compare(pane.month.getFullYear(), 2027);
                compare(pane.selectedDate.getDate(), 1);
                compare(pane.selectedEvents.length, 2);
                mouseClick(findChild(week, "calendarWeekNext"));
                compare(friday.date.getDate(), 8);
                mouseClick(findChild(week, "calendarWeekBack"));
                mouseClick(findChild(week, "calendarWeekTitle"));
                compare(pane.selectedDate.getDate(), 31);
                pane.split = true;
                pane.x = 155;
                pane.width = 700;
                mouseClick(findChild(meeting, "calendarMeeting"));
                compare(pane.selectedDate.getDate(), 1);
                verify(findChild(pane, "calendarMonthPage").visible);
                verify(findChild(pane, "calendarAgendaPage").visible);
                verify(!findChild(pane, "calendarBack").visible);
                const agenda = findChild(pane, "calendarAgenda");
                tryVerify(() => !!agenda.itemAtIndex(1));
                const originalEvents = core.calendar.events;
                core.calendar.events = [dateEvent, soon];
                pane.service = Qt.binding(() => core.visibleCalendar("DP-Test"));
                compare(agenda.count, 2);
                core.desktop = {active_casts:1};
                compare(agenda.count, 0);
                compare(pane.emptyMessage, "События скрыты");
                verify(!findChild(pane,"calendarConnect").visible);
                compare(pane.meeting, null);
                verify(!findChild(meeting, "calendarJoin").visible);
                compare(friday.events, 0);
                core.desktop = {active_casts:0};
                tryVerify(() => !!agenda.itemAtIndex(1));
                pane.service = {events:[dateEvent, soon]};
                core.calendar.events = originalEvents;
                tryVerify(() => !!agenda.itemAtIndex(1));
                const eventButton = index => findChild(agenda.itemAtIndex(index), "calendarEventSurface");
                tryVerify(() => eventButton(0).height >= 34 && eventButton(0).height <= 38);
                verify(!eventButton(0).actionable && eventButton(1).actionable);
                verify(eventButton(1).height <= 38);
                const longTitle = "Обсуждение совместной работы команды над новым проектом";
                pane.service = {events: [dateEvent, Object.assign({}, soon, {title: longTitle})]};
                tryVerify(() => !!agenda.itemAtIndex(1) && findChild(agenda.itemAtIndex(1), "calendarEventTitle").lineCount > 1);
                const title = findChild(agenda.itemAtIndex(1), "calendarEventTitle");
                tryVerify(() => title.height >= title.contentHeight && eventButton(1).height > eventButton(0).height);
                verify(!title.truncated);
                pane.changeMonth(-1);
                compare(pane.selectedDate.getDate(), 31);
                const ongoing = {title: "В процессе", start: time(-30), end: time(20), link: "file:///tmp/test"};
                pane.service = {events: [ongoing, dateEvent, soon]};
                compare(pane.meeting.event.title, "Встреча");
                pane.now = time(-1);
                compare(pane.meeting.event.title, "В процессе");
                verify(!findChild(meeting, "calendarJoin").visible);
                pane.now = time(10);
                compare(pane.meeting.event.title, "Встреча");
                pane.now = time(40);
                compare(pane.meeting, null);
                pane.split = false;
                pane.x = 585;
                pane.width = 290;
                pane.service = previous;
                pane.now = current;
                pane.selectDay(current);
                pane.back();
            }
            function checkCalendar() {
                tryCompare(core, "ready", true);
                const reminder = findChild(controls, "meetingReminder");
                compare(reminder.current, 10);
                reminder.edited(20);
                tryCompare(reminder, "current", 20);
                reminder.edited(10);
                tryCompare(reminder, "current", 10);
                const calendar = core.calendar;
                const first = Quickshell.env("FIRST") === "yes";
                if (first) {
                    compare(calendar.url, "");
                    compare(pane.emptyMessage, "Календарь не подключён");
                    pane.openDay(pane.today);
                    const connect = findChild(pane,"calendarConnect");
                    tryVerify(() => connect.visible);
                    connect.click();
                    verify(pane.requested);
                    pane.back();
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
                pane.openDay(offset(3));
                compare(pane.emptyMessage, "На этот день событий нет");
                verify(!findChild(pane,"calendarConnect").visible);
                pane.openDay(date);
                wait(350);
                verify(pane.details);
                compare(pane.selectedEvents.length, 2);
                verify(!pane.isCurrent(pane.selectedEvents[0]));
                verify(pane.isCurrent(pane.selectedEvents[1]));
                verify(pane.selectedEvents[1].link.endsWith("1234"));
                verify(pane.back());
                verify(!pane.back());
                compare(pane.meeting.event.title, "Встреча");
                checkWeek();
                calendar.sync("https://other.invalid/", "demo", "invalid");
                compare(pane.syncStatus, "Обновляем…");
                tryCompare(calendar, "busy", false);
                verify(!!calendar.error);
                compare(pane.syncStatus, calendar.error);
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
