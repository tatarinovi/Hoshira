pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    required property string executable
    property var services: []
    property string issue: ""
    readonly property int failures: services.filter(row => row.state === "failed").length
    readonly property bool busy: task.running
    readonly property var labels: ({
        active: "Работает", inactive: "Остановлена", failed: "Сбой", activating: "Запускается",
        deactivating: "Останавливается", missing: "Не установлена", unknown: "Нет данных"
    })
    spacing: 16
    Component.onCompleted: refresh()
    function refresh(): void {
        if (busy) return;
        services = [];
        issue = "";
        if (!executable) {
            issue = "Нет пути к программе Hoshira. Проверьте соединение с ядром и повторите проверку.";
            return;
        }
        task.command = ["env", executable, "diagnostics"];
        task.running = true;
    }
    function finish(code: int, output: string): void {
        try {
            const data = JSON.parse(output);
            if (code || data.ok !== true || !Array.isArray(data.services)) throw Error();
            if (!data.available) {
                issue = "Не удалось связаться с пользовательским systemd. Проверьте доступ к сеансу.";
                return;
            }
            if (!data.services.length || data.services.some(r => !r || !r.title || !r.unit || !labels[r.state])) throw Error();
            services = data.services.filter(r => r.state === "failed").concat(data.services.filter(r => r.state !== "failed"));
        } catch (_) {
            issue = "Не удалось получить отчёт. Проверьте версию Hoshira и доступность команды hoshira diagnostics.";
        }
    }
    function hint(row: var): string {
        if (row.state === "failed") {
            switch (row.result) {
            case "timeout": return "Истекло время ожидания. Проверьте доступность зависимостей.";
            case "start-limit-hit": return "Слишком много попыток запуска. Сначала устраните причину сбоя.";
            case "oom-kill": return "Служба завершена из-за нехватки памяти.";
            case "exit-code": return "Служба завершилась с ошибкой. Проверьте её настройки.";
            case "signal": case "core-dump": return "Процесс прерван. Проверьте версию программы и её зависимостей.";
            default: return "Проверьте состояние службы в терминале.";
            }
        }
        if (row.state === "missing" && row.unit === "yandex-music.service") return "Необязательная служба плеера.";
        if (row.state === "missing") return "При запуске через ./dev run установка службы не требуется.";
        if (row.state === "unknown") return "Повторите проверку через несколько секунд.";
        if (row.enabled === "masked" || row.enabled === "masked-runtime") return "Запуск службы запрещён в systemd.";
        if (row.enabled === "enabled") return "Автозапуск включён";
        if (row.enabled === "disabled") return "Автозапуск выключен";
        return "";
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => page.finish(code, reply.text)
    }
    SettingsGroup {
        heading: "Состояние служб"
        icon: "performance"
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: page.busy ? "Проверка…" : page.issue || (page.failures
                    ? "Служб со сбоем · " + page.failures : "Сбоев нет")
                color: page.issue || page.failures ? Tokens.warning : Tokens.text
            }
            ActionButton {
                objectName: "refreshDiagnostics"
                text: "Обновить"
                Accessible.description: "Проверить статус без перезапуска служб"
                enabled: !page.busy
                onClicked: page.refresh()
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: !page.link.ready || page.link.needsUpdate
            text: !page.link.ready ? "Интерфейс не подключён к ядру." : "Обновите ядро для совместимости с интерфейсом."
            color: Tokens.warning
            wrapMode: Text.Wrap
        }
        Repeater {
            model: page.services
            ColumnLayout {
                id: row
                required property var modelData
                Layout.fillWidth: true
                spacing: 4
                Rectangle {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 4
                    color: Qt.alpha(Tokens.text, 0.10)
                    implicitHeight: 1
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    PageText {
                        Layout.fillWidth: true
                        text: row.modelData.title
                        font.pixelSize: Tokens.body
                        font.weight: Font.Medium
                        color: Tokens.text
                        wrapMode: Text.Wrap
                    }
                    PageText {
                        text: page.labels[row.modelData.state]
                        color: row.modelData.state === "failed" ? Tokens.warning : row.modelData.state === "active" ? Tokens.accent : Tokens.muted
                    }
                }
                PageText {
                    Layout.fillWidth: true
                    text: [row.modelData.unit, page.hint(row.modelData)].filter(Boolean).join(" · ")
                    wrapMode: Text.Wrap
                }
                PageText {
                    Layout.fillWidth: true
                    visible: row.modelData.state === "failed"
                    text: "systemctl --user status " + row.modelData.unit
                    font.family: Tokens.monoFont
                    font.pixelSize: Tokens.caption
                    color: Tokens.text
                    wrapMode: Text.WrapAnywhere
                }
            }
        }
    }
}
