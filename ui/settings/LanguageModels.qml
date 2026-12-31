pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        return (bytes / 1048576).toLocaleString(Qt.locale(Tr.localeName), "f", 1) + Tr.t("common.mib");
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.service.issue || (page.service.operation === "list" ? Tr.t("languageModels.checkingModels")
                : page.service.busy ? Tr.t("languageModels.closeSettings")
                : Tr.t("languageModels.needOnly"))
            color: page.service.issue ? Tokens.warning : Tokens.muted
        }
        ActionButton {
            text: Tr.t("common.refresh")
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
                            font.pixelSize: Tokens.body
                            text: row.modelData.title
                            wrapMode: Text.Wrap
                        }
                        PageText {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            font.pixelSize: Tokens.caption
                            text: row.external ? Tr.t("languageModels.systemModel") : row.modelData.installed ? Tr.t("languageModels.installed")
                                : page.sizeLabel(row.modelData.bytes)
                        }
                    }
                    ActionButton {
                        objectName: "modelAction-" + row.modelData.id
                        visible: !row.external
                        text: row.working ? (page.service.operation === "install" ? Tr.t("languageModels.install") : Tr.t("languageModels.delete"))
                            : row.confirming ? Tr.t("common.cancel") : row.modelData.installed ? Tr.t("common.delete") : Tr.t("common.install")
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
                        text: Tr.t("common.delete")
                        enabled: !page.service.busy && row.confirming
                        onClicked: {
                            page.confirming = "";
                            page.service.change(row.modelData.id, true);
                        }
                    }
                    PageText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: Tr.t("languageModels.deleteModelNeed")
                        color: Tokens.warning
                    }
                }
            }
        }
    }
    ModelGroup {
        heading: Tr.t("common.recognitionText")
        kind: "ocr"
        icon: "capture"
        description: Tr.t("languageModels.tesseractTextScreen")
    }
    ModelGroup {
        heading: Tr.t("common.translationWithoutNetwork")
        kind: "translation"
        icon: "keyboard"
        description: page.service.runtimeBytes && !page.service.runtimeError
            ? Tr.t("languageModels.firstDownload") + page.sizeLabel(page.service.runtimeBytes) : ""
        PageText {
            Layout.fillWidth: true
            text: page.service.runtimeError
            color: Tokens.warning
            wrapMode: Text.Wrap
            visible: !!text
        }
    }
}
