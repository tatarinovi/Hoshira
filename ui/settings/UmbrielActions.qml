pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

RowLayout {
    id: bar
    required property UmbrielPane pane
    readonly property UmbrielFile file: pane.config
    readonly property bool preview: file.remaining > 0
    readonly property string issue: file.issue || file.schemaIssue
        || (pane.section === 4 && pane.editorItem?.issue ? "" : pane.validationError)
    spacing: 8
    PageText {
        Layout.fillWidth: true
        text: bar.preview ? Tr.t("umbrielActions.saveCancel") + bar.file.remaining + Tr.t("common.seconds")
            : bar.issue || (bar.file.busy ? Tr.t("umbrielActions.checkingSettings")
            : bar.file.dirty ? Tr.t("umbrielActions.configToml") + bar.file.changes.length
            : bar.file.feedback || "Umbriel  ·  config.toml")
        wrapMode: Text.Wrap
        maximumLineCount: 3
        color: bar.issue ? Tokens.warning : bar.preview || bar.file.dirty ? Tokens.accent : Tokens.muted
    }
    ActionButton {
        objectName: "umbrielDiscard"
        text: bar.preview ? Tr.t("common.restore") : bar.file.dirty ? Tr.t("common.reset") : bar.pane.section === 4 ? Tr.t("umbrielActions.file") : Tr.t("common.refresh")
        enabled: bar.preview || !bar.file.busy
        onClicked: {
            if (bar.preview) bar.file.confirm(false);
            else {
                bar.file.refresh();
                if (bar.pane.section !== 4 || !bar.pane.editorItem?.issue) bar.pane.editorItem?.refresh?.();
            }
        }
    }
    ActionButton {
        objectName: "umbrielSave"
        text: bar.preview ? Tr.t("umbrielActions.keep") : Tr.t("common.apply")
        enabled: bar.preview || (bar.file.dirty && !bar.file.busy && !bar.pane.validationError && !bar.pane.link.needsUpdate)
        selected: enabled
        onClicked: bar.preview ? bar.file.confirm(true) : bar.file.save()
    }
}
