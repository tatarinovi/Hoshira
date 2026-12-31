pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// Owned by the session, not by the island on a particular monitor.
Scope {
    id: terminal
    required property string executable
    property string command: ""
    property string directory: ""
    property bool pending: false
    property bool running: false
    signal started(string command)
    signal finished(string text, bool success)

    function request(input: string, project: string): void {
        if (running || pending || !input.trim()) return;
        const data = Quickshell.env("XDG_DATA_HOME") || "";
        const home = Quickshell.env("HOME") || "";
        const base = data.startsWith("/") ? data : home.startsWith("/") ? home + "/.local/share" : "";
        directory = project || (base ? base + "/hoshira/assistant" : "");
        // Do not display invisible control characters in a confirmation prompt.
        const unsafe = /[\x00-\x08\x0b-\x1f\x7f\u202a-\u202e\u2066-\u2069]/;
        if (!directory.startsWith("/") || unsafe.test(input) || unsafe.test(directory)) {
            finished(Tr.t("assistantShell.checkPathProjectCommands"), false);
            return;
        }
        command = input;
        pending = true;
    }

    function confirm(): void {
        if (!pending || running) return;
        running = true;
        pending = false;
        runner.reply = null;
        started(command);
        runner.command = [executable, "assistant-shell"];
        runner.running = true;
    }

    function cancel(): void {
        if (running) runner.write("cancel\n");
        else {
            pending = false;
            command = "";
            directory = "";
        }
    }

    Process {
        id: runner
        property var reply: null
        stdinEnabled: true
        onStarted: write(JSON.stringify({command: terminal.command, directory: terminal.directory}) + "\n")
        stdout: SplitParser {
            onRead: line => {
                try { runner.reply = JSON.parse(line); }
                catch (_) { runner.reply = null; }
            }
        }
        onExited: {
            terminal.command = "";
            terminal.directory = "";
            terminal.running = false;
            terminal.finished(runner.reply?.text || Tr.t("assistantShell.failedRunCommand"), !!runner.reply?.success);
        }
    }
}
