pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// One inhibitor for the whole shell. stdin EOF (also on crash/reload) releases it.
// A bounded read expires even if the UI event loop stops responding.
Scope {
    id: awake
    property double until: 0
    readonly property bool active: until > 0
    readonly property string deadline: active ? Qt.formatTime(new Date(until), "HH:mm") : ""
    property string issue: ""
    property bool keepScreen: false
    property bool waiting: false
    property bool stopping: false
    readonly property bool busy: waiting || stopping
    signal released()
    function hold(minutes: int): void {
        if (busy || ![30,60,120].includes(minutes)) return;
        issue = "";
        waiting = true;
        if (active) {
            process.write(String(minutes * 60) + "\n");
        } else {
            process.command = ["env", "systemd-inhibit", "--what=sleep", "--mode=block",
                "--no-ask-password", "--who=Hoshira", Tr.t("keepAwake.whyPause"),
                "bash", "-c", protocol, "hoshira-awake", String(minutes * 60)];
            process.running = true;
        }
    }
    // stdin contains only fixed durations or 'stop'. A renewal adds to the current deadline.
    readonly property string protocol: 'end=$((SECONDS + $1)); while (( end > SECONDS )); do '
        + 'left=$((end - SECONDS)); ((left > 0)) || break; echo "$left"; '
        + 'read -r -t "$left" add || exit 0; '
        + 'case "$add" in 1800|3600|7200) end=$((end + add));; *) exit 0;; esac; done'
    function stop(): void {
        if (stopping || (!waiting && !active)) return;
        stopping = true;
        waiting = false;
        if (active) process.write("stop\n");
        else process.running = false;
    }
    Timer {
        interval: 5000
        running: awake.waiting
        onTriggered: {
            awake.issue = Tr.t("keepAwake.service");
            awake.stop();
        }
    }
    Process {
        id: process
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (awake.stopping || !/^[1-9][0-9]*$/.test(line)) return;
                awake.until = Date.now() + Number(line) * 1000;
                awake.waiting = false;
            }
        }
        onExited: code => {
            if (!awake.stopping && (code !== 0 || awake.waiting))
                awake.issue = Tr.t("keepAwake.failedSleepCheckSystemdInhibit");
            awake.waiting = false;
            awake.until = 0;
            awake.keepScreen = false;
            awake.stopping = false;
            awake.released();
        }
    }
}
