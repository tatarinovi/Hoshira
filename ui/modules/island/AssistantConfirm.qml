pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../services"
import "../../design"

// Only an explicit click runs the command. The first Enter just opens this dialog.
Popup {
    id: dialog
    required property AssistantService service
    modal: true
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape
    padding: 18
    width: Math.min(560,parent.width-24)
    height: Math.min(340,parent.height-16)
    anchors.centerIn: parent
    background: PopupSurface {}
    visible: service.terminal.pending
    onClosed: if (service.terminal.pending) service.terminal.cancel()
    onOpened: {
        command.cursorPosition = 0;
        cancel.forceActiveFocus();
    }
    contentItem: ColumnLayout {
        spacing: 10
        RowLayout {
            Glyph { kind:"command"; ink:Tokens.warning }
            IslandLabel {
                lineHeight: 1
                text: Tr.t("assistantConfirm.runQuestion")
                font.weight: Font.DemiBold
                font.pixelSize: Tokens.subtitle
            }
        }
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            TextArea {
                id: command
                objectName: "assistantShellPreview"
                text: Tr.t("assistantConfirm.folder") + dialog.service.terminal.directory + Tr.t("assistantConfirm.command") + dialog.service.terminal.command
                readOnly: true
                selectByMouse: true
                selectionColor: Tokens.accent
                selectedTextColor: Tokens.accentInk
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                color: Tokens.text
                font.family: Tokens.monoFont
                font.pixelSize: Tokens.body
                background: Rectangle { radius: Tokens.radius; color: Tokens.surface }
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            ActionButton {
                id: cancel
                objectName: "assistantShellCancel"
                text: Tr.t("common.cancel")
                onClicked: dialog.service.terminal.cancel()
            }
            ActionButton {
                objectName: "assistantShellConfirm"
                selected: true
                text: Tr.t("assistantConfirm.run")
                onClicked: dialog.service.terminal.confirm()
            }
        }
    }
}
