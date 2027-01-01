pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../services"
import "../../design"

PopupSurface {
    id: box
    radius: Math.min(26, height / 2)
    required property NaomiChat chat
    readonly property bool failed: !!chat.error && !chat.loaded
    readonly property bool setup: !chat.busy && (!!chat.problem || failed)
    implicitHeight: Math.max(50, content.implicitHeight + 12)
    function focusEditor(): void {
        if (setup) setupButton.forceActiveFocus();
        else editor.forceActiveFocus();
    }
    RowLayout {
        id: content
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 7 }
        spacing: Tokens.gap
        Text {
            visible: box.setup
            Layout.fillWidth: true
            Layout.minimumWidth: 40
            Layout.leftMargin: 6
            font.family: Tokens.uiFont; font.pixelSize: Tokens.label
            color: Tokens.text
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            text: box.failed ? box.chat.error : box.chat.problem
        }
        ActionButton {
            id: setupButton
            visible: box.setup
            text: box.failed ? Tr.t("common.retry") : Tr.t("chatComposer.configure")
            onClicked: box.failed ? box.chat.ensure() : box.chat.configure()
        }
        Flickable {
            id: scroll
            visible: !box.setup
            Layout.fillWidth: true
            Layout.minimumWidth: 25
            Layout.preferredHeight: Math.min(100, Math.max(36, editor.implicitHeight))
            contentHeight: editor.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            TextArea.flickable: TextArea {
                id: editor
                objectName: "naomi-input"
                enabled: box.chat.loaded
                Accessible.name: Tr.t("chatComposer.accessibleName")
                text: box.chat.draft
                placeholderText: box.chat.error || (box.chat.loaded ? Tr.t("chatComposer.compose") : Tr.t("chatComposer.chat"))
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                color: Tokens.text
                placeholderTextColor: Tokens.muted
                selectionColor: Tokens.panelSelection
                selectedTextColor: Tokens.text
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.body
                padding: 8
                background: null
                onTextChanged: if (activeFocus && text !== box.chat.draft) box.chat.edit(text)
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        box.chat.close();
                        event.accepted = true;
                    } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                               && !(event.modifiers & Qt.ShiftModifier) && !inputMethodComposing) {
                        box.chat.send();
                        event.accepted = true;
                    }
                }
            }
        }
        ActionButton {
            objectName: "naomi-send"
            visible: !box.setup
            enabled: box.chat.busy || (box.chat.loaded && !!box.chat.draft.trim())
            Accessible.name: box.chat.busy ? Tr.t("common.stop") : Tr.t("common.send")
            implicitWidth: 36
            implicitHeight: 36
            background: Rectangle { color: Tokens.accent; radius: width / 2 }
            contentItem: Item {
                Glyph { visible: !box.chat.busy; anchors.centerIn: parent; kind: "send"; ink: Tokens.accentInk; size: 18 }
                Rectangle { visible: box.chat.busy; anchors.centerIn: parent; width: 12; height: 12; radius: 3; color: Tokens.accentInk }
            }
            onClicked: {
                if (box.chat.busy) box.chat.stop();
                else box.chat.send();
                box.focusEditor();
            }
        }
    }
    Connections {
        target: box.chat
        function onLoadedChanged() { if (box.visible && box.chat.loaded) box.focusEditor(); }
    }
}
