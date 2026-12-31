pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../design"

Rectangle {
    id: dialog
    required property var request
    readonly property bool pending: !!request && !request.isCompleted && !request.isCancelled
    readonly property bool waiting: pending && !!request.isResponseRequired
    readonly property var identity: request?.selectedIdentity ?? null
    readonly property var accounts: request?.identities ?? []
    readonly property string hint: request?.supplementaryMessage || (request?.failed ? Tr.t("polkitDialog.failedConfirmAction") : "")
    radius: Tokens.radius + 8
    color: Tokens.panel
    implicitHeight: contents.implicitHeight + 44
    onRequestChanged: reset()
    onWaitingChanged: reset()
    onIdentityChanged: reset()
    function reset(): void {
        response.clear();
        if (waiting) Qt.callLater(focusResponse);
    }
    function focusResponse(): void {
        if (waiting) response.forceActiveFocus();
    }
    function cancel(): void {
        response.clear();
        if (pending) request.cancelAuthenticationRequest();
    }
    function submit(): void {
        if (!waiting || !response.text.length) return;
        request.submit(response.text);
        response.clear();
    }
    Keys.onEscapePressed: cancel()
    component LabelText: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        color: Tokens.text
        wrapMode: Text.Wrap
    }
    ColumnLayout {
        id: contents
        anchors.fill: parent
        anchors.margins: 22
        spacing: 12
        RowLayout {
            spacing: 10
            Glyph { kind: "shield"; ink: Tokens.accent; size: 25 }
            LabelText {
                text: Tr.t("polkitDialog.confirm")
                font.family: Tokens.headingFont
                font.pixelSize: Tokens.title
                font.weight: Font.DemiBold
            }
        }
        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(150, details.implicitHeight)
            Layout.minimumHeight: 32
            contentWidth: width
            contentHeight: details.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            ColumnLayout {
                id: details
                width: parent.width - 10
                spacing: 5
                LabelText { text: dialog.request?.message || "" }
                LabelText {
                    text: dialog.request?.actionId || ""
                    font.pixelSize: Tokens.caption
                    color: Tokens.muted
                }
            }
        }
        RowLayout {
            Glyph { kind: "account"; size: 18; muted: true }
            LabelText {
                text: (dialog.identity?.isGroup ? Tr.t("polkitDialog.group") : "") + (dialog.identity?.string ?? "")
                font.weight: Font.DemiBold
            }
            ActionButton {
                visible: dialog.accounts.length > 1
                text: Tr.t("polkitDialog.change")
                onClicked: {
                    const index = dialog.accounts.indexOf(dialog.identity);
                    dialog.request.selectedIdentity = dialog.accounts[(index + 1) % dialog.accounts.length];
                }
            }
        }
        LabelText {
            visible: !!text
            text: dialog.hint
            color: dialog.request?.supplementaryIsError || dialog.request?.failed ? Tokens.warning : Tokens.muted
            maximumLineCount: 3
            elide: Text.ElideRight
        }
        Field {
            id: response
            objectName: "polkitResponse"
            Layout.fillWidth: true
            enabled: dialog.waiting
            focus: enabled
            placeholderText: enabled ? (dialog.request?.inputPrompt || Tr.t("common.password")) : Tr.t("polkitDialog.waitingConfirmation")
            echoMode: TextInput.Password
            passwordMaskDelay: 0
            inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            onAccepted: dialog.submit()
            onVisibleChanged: if (!visible) clear()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            ActionButton {
                Layout.fillWidth: true
                text: Tr.t("common.cancel")
                onClicked: dialog.cancel()
            }
            ActionButton {
                Layout.fillWidth: true
                selected: true
                enabled: dialog.waiting && response.text.length > 0
                text: Tr.t("common.confirm")
                onClicked: dialog.submit()
            }
        }
    }
}
