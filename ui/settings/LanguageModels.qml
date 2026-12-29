pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property LanguageModelService service: link.languageModels
    property string confirming: ""
    spacing: 16
    Component.onCompleted: if (!service.issue) service.refresh()
    function sizeLabel(bytes: real): string {
        return (bytes / 1048576).toLocaleString(Qt.locale("ru_RU"), "f", 1) + " МиБ";
    }
    RowLayout {
        Layout.fillWidth: true
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.service.issue || (page.service.operation === "list" ? "Проверяем модели…"
                : page.service.busy ? "Можно закрыть настройки. Операция продолжится."
                : "Сеть нужна для установки. Распознавание и перевод выполняются на компьютере.")
            color: page.service.issue ? Tokens.warning : Tokens.muted
        }
        ActionButton {
            text: "Обновить"
            objectName: "modelsRefresh"
            enabled: !page.service.busy
            onClicked: {
                page.confirming = "";
                page.service.refresh();
            }
        }
    }
    component ModelGroup: SettingsGroup {
        id: section
        required property string kind
        visible: entries.count > 0
        Repeater {
            id: entries
            model: page.service.models.filter(m => m.kind === section.kind)
            ColumnLayout {
                id: row
                required property var modelData
                readonly property bool working: page.service.target === modelData.id
                readonly property bool confirming: page.confirming === modelData.id
                readonly property bool external: modelData.installed && !modelData.managed
                Layout.fillWidth: true
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        PageText {
                            Layout.fillWidth: true
                            color: Tokens.text
                            text: row.modelData.title
                            wrapMode: Text.Wrap
                        }
                        PageText {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            font.pixelSize: Tokens.caption
                            text: row.external ? "Установлена вне Hoshira" : row.modelData.installed ? "Установлена в Hoshira"
                                : "Загрузка · " + page.sizeLabel(row.modelData.bytes)
                        }
                    }
                    ActionButton {
                        objectName: "modelAction-" + row.modelData.id
                        visible: !row.external
                        text: row.working ? (page.service.operation === "install" ? "Установка…" : "Удаление…")
                            : row.confirming ? "Отмена" : row.modelData.installed ? "Удалить" : "Установить"
                        enabled: !page.service.busy && !row.external
                            && (row.modelData.installed || section.kind !== "translation" || !page.service.runtimeError)
                        onClicked: {
                            page.confirming = row.confirming || !row.modelData.installed ? "" : row.modelData.id;
                            if (!row.modelData.installed) page.service.change(row.modelData.id, false);
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: row.confirming
                    ActionButton {
                        objectName: "confirmRemoval-" + row.modelData.id
                        text: "Удалить"
                        enabled: !page.service.busy && row.confirming
                        onClicked: {
                            page.confirming = "";
                            page.service.change(row.modelData.id, true);
                        }
                    }
                    PageText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: "Удалить личную модель? Для повторной установки потребуется сеть."
                        color: Tokens.warning
                    }
                }
            }
        }
    }
    ModelGroup {
        heading: "Распознавание текста"
        kind: "ocr"
        icon: "capture"
        description: "Языки Tesseract для выделенной области снимка. Системные модели доступны только для чтения."
    }
    ModelGroup {
        heading: "Перевод без сети"
        kind: "translation"
        icon: "keyboard"
        description: "Выберите направление перевода распознанного текста."
            + (page.service.runtimeBytes && !page.service.runtimeError ? " При первой установке дополнительно загрузится движок перевода · " + page.sizeLabel(page.service.runtimeBytes) + "." : "")
        PageText {
            Layout.fillWidth: true
            text: page.service.runtimeError
            color: Tokens.warning
            wrapMode: Text.Wrap
            visible: !!text
        }
    }
}
