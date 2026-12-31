// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    required property var link
    readonly property string url: link.preferences.calendar?.url ?? ""
    readonly property string user: link.preferences.calendar?.user ?? ""
    readonly property string account: JSON.stringify([url, user])
    property var events: []
    property string error: ""
    readonly property bool busy: deadline.running || confirmation.running
    property string pending: ""
    property string source: ""
    property string target: ""
    property var staged: []
    property string updated: ""

    function sync(address: string, login: string, password: string): void {
        if (busy || worker.running || !address || !login) return;
        error = "";
        source = account;
        target = JSON.stringify([address, login]);
        pending = JSON.stringify({url:address, user:login, password:password});
        deadline.restart();
        worker.running = true;
    }
    function refresh(): void { sync(url, user, ""); }
    function publish(rows: var): void {
        events = rows;
        updated = Qt.formatTime(new Date(), "HH:mm");
        error = "";
    }
    function changed(): void {
        if (confirmation.running && account === target) {
            confirmation.stop();
            publish(staged);
            staged = [];
            return;
        }
        confirmation.stop();
        staged = [];
        error = "";
        events = [];
        updated = "";
        if (deadline.running) {
            // The previous account was replaced or disconnected during a request.
            source = "";
            worker.running = false;
        } else {
            refresh();
        }
    }
    onAccountChanged: Qt.callLater(changed)

    function finish(code: int, output: string): void {
        pending = "";
        if (!deadline.running) return;
        deadline.stop();
        if (source !== account) {
            Qt.callLater(refresh);
            return;
        }
        if (code !== 0) {
            error = Tr.t("calendarService.failedStartCalendarCheckPython");
            return;
        }
        try {
            const reply = JSON.parse(output);
            if (!reply.connected || !Array.isArray(reply.events)) {
                error = reply.error || Tr.t("calendarService.failedReadCalendar");
            } else if (target === account) {
                publish(reply.events);
            } else if (link.ready && !link.needsUpdate) {
                // Keep the existing agenda until Rust confirms the new account.
                const [address, login] = JSON.parse(target);
                staged = reply.events;
                confirmation.start();
                link.setOption("calendar", {url:address, user:login});
            } else {
                error = Tr.t("calendarService.coreUnavailableConnection");
            }
        } catch (e) { error = Tr.t("calendarService.replyCalendar"); }
    }
    Timer { interval: 900000; repeat: true; running: !!service.url; onTriggered: service.refresh() }
    Timer {
        id: confirmation
        interval: 5000
        onTriggered: {
            service.staged = [];
            service.error = Tr.t("calendarService.coreCalendar");
        }
    }
    Timer {
        id: deadline
        interval: 120000
        onTriggered: {
            worker.running = false;
            service.pending = "";
            service.error = Tr.t("calendarService.calendar");
        }
    }
    Process {
        id: worker
        command: ["/bin/sh", "-c", 'py="$HOME/.local/lib/hoshira/calendar/bin/python"; [ -x "$py" ] || py=python3; exec "$py" -I "$1"', "calendar", decodeURIComponent(Qt.resolvedUrl("caldav_worker.py").toString().slice(7))]
        stdinEnabled: true
        onStarted: {
            write(service.pending + "\n");
            service.pending = "";
        }
        // Parser diagnostics may contain fragments of a private event.
        stderr: StdioCollector {}
        stdout: StdioCollector { id: reply }
        onExited: code => service.finish(code, reply.text)
    }
}
