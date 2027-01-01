pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell.Io

// The Rust child holds the private frame until the editor saves or closes.
Process {
    id: job
    required property string executable
    required property string output
    property bool pointer: false
    property string frame: ""
    property var outputs: []
    property var windows: []
    property bool windowEditor: false
    property bool pickingWindow: false
    signal windowSaved(string path, int index)
    property string result: ""
    property bool copying: false
    property bool saving: false
    property bool cancelled: false
    property bool restart: false
    signal saved(string path, bool copy)
    signal failed(string message)
    stdinEnabled: true

    function start(): void {
        if (running) {
            cancel();
            restart = true;
            return;
        }
        cancelled = false;
        saving = false;
        command = [executable, "capture", "freeze", output, String(pointer), "desktop"];
        running = true;
    }
    function cancel(): void {
        restart = false;
        frame = "";
        windows = [];
        outputs = [];
        pickingWindow = false;
        cancelled = true;
        if (running && !saving) write("cancel\n");
    }
    function captureWindow(index: int): void {
        if (!frame || saving || pickingWindow || !running || !windows[index]) return;
        copying = true;
        pickingWindow = windowEditor;
        saving = !windowEditor;
        write((windowEditor ? "edit-window " : "window ") + index + "\n");
    }
    function commit(copy: bool): void {
        if (!frame || saving || pickingWindow || !running) return;
        copying = copy;
        saving = true;
        write("save\n");
    }
    stdout: SplitParser {
        onRead: data => {
            if (job.cancelled) return;
            let response;
            try { response = JSON.parse(data); } catch (_) { job.failed(Tr.t("frozenShot.reply")); return; }
            if (!response.ok) job.failed(response.error.message);
            else if (response.event === "frozen") {
                job.windowEditor = response.window_editor === true;
                job.outputs = response.outputs ?? [];
                job.windows = response.windows ?? [];
                job.result = response.result;
                job.frame = response.frame;
            } else if (response.event === "window-saved") {
                job.pickingWindow = false;
                job.windowSaved(response.path, response.index);
            } else if (response.event === "saved") job.saved(response.path, job.copying);
        }
    }
    onExited: code => {
        if (restart) {
            restart = false;
            Qt.callLater(start);
        } else if (!cancelled && code !== 0) failed(Tr.t("frozenShot.capture"));
    }
}
