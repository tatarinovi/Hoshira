pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: file
    required property string executable
    required property string section
    property var value: null
    property string fileName: ""
    property string modifier: "Super"
    property string revision: ""
    property string issue: ""
    property string feedback: ""
    readonly property bool busy: process.running
    signal accepted
    Component.onCompleted: refresh()

    function refresh(): void {
        invoke([]);
    }
    function save(patch: var): void {
        if (revision)
            invoke([revision, JSON.stringify(patch)]);
    }
    function invoke(extra: var): void {
        if (busy)
            return;
        feedback = "";
        issue = "";
        if (!executable) {
            issue = Tr.t("presetFile.hoshiraUnavailableCheckConnection");
            return;
        }
        process.command = [executable, "preset", section, ...extra];
        process.running = true;
    }

    Process {
        id: process
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (!data.ok) {
                        file.issue = data.error.message;
                        return;
                    }
                    file.fileName = data.file;
                    file.modifier = data.modifier || "Super";
                    file.value = data.value;
                    file.revision = data.revision;
                    file.feedback = data.changed ? Tr.t("presetFile.saved") + data.file : "";
                    file.accepted();
                } catch (e) {
                    file.issue = Tr.t("common.failedReadReplyHoshira");
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0 && !file.issue)
                file.issue = Tr.t("presetFile.checkAccessNiri");
        }
    }
}
