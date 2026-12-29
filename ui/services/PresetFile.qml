pragma ComponentBehavior: Bound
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
            issue = "Hoshira недоступна. Проверьте подключение к ядру.";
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
                    file.feedback = data.changed ? "Сохранено в " + data.file : "";
                    file.accepted();
                } catch (e) {
                    file.issue = "Не удалось прочитать ответ Hoshira.";
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0 && !file.issue)
                file.issue = "Проверьте доступ к файлам Niri.";
        }
    }
}
