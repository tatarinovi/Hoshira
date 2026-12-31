pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../design"
import "../services"

FocusScope {
    property string executable: ""
    property bool translateOnOpen: false
    property bool pendingTranslation: false
    function translateOnce(): void {
        if (!pendingTranslation || ocr.busy || ocr.listing) return;
        pendingTranslation = false;
        const ru = (result.text.match(/[а-яё]/gi) || []).length;
        const en = (result.text.match(/[a-z]/gi) || []).length;
        if (ru === en) return;
        const pair = ru > en ? "ru_en" : "en_ru";
        if (ocr.directions.includes(pair)) ocr.translate(pair,result.text);
        else if (!ocr.translationIssue) ocr.translationIssue = Tr.t("shotOcr.installTranslationHint").arg(ru > en ? "RU → EN" : "EN → RU");
    }
    id: pane
    objectName: "shotOcr"
    required property string path
    signal back()
    signal copied()
    readonly property string issue: ocr.error
    readonly property bool busy: ocr.busy
    readonly property var languages: ocr.models
    function copyResult(): void {
        const content = result.selectedText || result.text;
        if (busy || !content) return;
        Quickshell.clipboardText = content;
        copied();
    }
    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape) pane.back();
        // Keep editor shortcuts and monitor switching out of the text dialog.
        e.accepted = true;
    }
    ShotOcrService {
        id: ocr
        path: pane.path
        executable: pane.executable
        onListingChanged: Qt.callLater(pane.translateOnce)
        onBusyChanged: Qt.callLater(pane.translateOnce)
        onRecognized: text => {
            result.text = text;
            pane.pendingTranslation = pane.translateOnOpen;
            Qt.callLater(pane.translateOnce);
            result.cursorPosition = 0;
            result.forceActiveFocus();
        }
    }
    Rectangle { anchors.fill: parent; color: Tokens.scrim }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    PopupSurface {
        width: Math.min(640, pane.width-24)
        height: Math.min(ocr.translated ? 590 : 466, pane.height-24)
        anchors.centerIn: parent
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10
            RowLayout {
                Text {
                    Layout.fillWidth: true
                    text: Tr.t("common.recognitionText")
                    font.family: Tokens.uiFont
                    font.pixelSize: Tokens.subtitle
                    font.weight: Font.DemiBold
                    color: Tokens.text
                    elide: Text.ElideRight
                }
                ActionButton { text: Tr.t("shotOcr.backEsc"); onClicked: pane.back() }
            }
            ListView {
                id: languages
                Layout.fillWidth: true
                Layout.preferredHeight: Tokens.itemHeight + 4
                visible: count > 0
                orientation: ListView.Horizontal
                clip: true
                spacing: 6
                model: ocr.models
                currentIndex: ocr.index
                ScrollBar.horizontal: ScrollBar {}
                delegate: ActionButton {
                    required property var modelData
                    required property int index
                    objectName: "ocr-" + modelData.code
                    text: ocr.label(modelData.code)
                    selected: index === ocr.index
                    enabled: !ocr.busy && !ocr.translating
                    onClicked: ocr.index = index
                }
            }
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                TextArea {
                    id: result
                    objectName: "ocrResult"
                    Accessible.name: Tr.t("shotOcr.text")
                    placeholderText: ocr.discovering ? Tr.t("shotOcr.checking") : ocr.busy ? Tr.t("shotOcr.localOcr") : ""
                    placeholderTextColor: Tokens.muted
                    textFormat: TextEdit.PlainText
                    selectByMouse: true
                    persistentSelection: true
                    wrapMode: TextEdit.Wrap
                    readOnly: ocr.busy || ocr.translating
                    onTextChanged: {
                        ocr.translated = "";
                        ocr.translationIssue = "";
                    }
                    padding: 12
                    font.family: Tokens.uiFont
                    font.pixelSize: Tokens.body
                    color: Tokens.text
                    selectionColor: Tokens.accent
                    selectedTextColor: Tokens.tint
                    background: Rectangle { radius: Tokens.radius; color: Tokens.surface }
                }
            }
            RowLayout {
                visible: !!pane.executable && !ocr.listing && !!result.text
                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.family: Tokens.uiFont
                    font.pixelSize: Tokens.caption
                    color: ocr.translationIssue ? Tokens.warning : Tokens.muted
                    textFormat: Text.PlainText
                    text: ocr.translationIssue || (ocr.translating ? Tr.t("shotOcr.local")
                        : !ocr.directions.length ? Tr.t("shotOcr.settingsTextTranslation")
                        : result.selectedText ? Tr.t("shotOcr.translateSelectionLocal") : Tr.t("shotOcr.translateTextLocal"))
                }
                Repeater {
                    model: ocr.directions
                    ActionButton {
                        required property string modelData
                        objectName: "translate-" + modelData
                        text: modelData === "en_ru" ? "EN → RU" : "RU → EN"
                        enabled: !ocr.busy && !ocr.translating && !!result.text.trim()
                        onClicked: ocr.translate(modelData, result.selectedText || result.text)
                    }
                }
            }
            ScrollView {
                visible: !!ocr.translated
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                TextArea {
                    id: translation
                    objectName: "translatedText"
                    Accessible.name: Tr.t("shotOcr.localTranslation")
                    text: ocr.translated
                    textFormat: TextEdit.PlainText
                    readOnly: true
                    selectByMouse: true
                    persistentSelection: true
                    wrapMode: TextEdit.Wrap
                    padding: 12
                    font.family: Tokens.uiFont
                    font.pixelSize: Tokens.body
                    color: Tokens.text
                    selectionColor: Tokens.accent
                    selectedTextColor: Tokens.tint
                    background: Rectangle { radius: Tokens.radius; color: Tokens.surface }
                }
            }
            ActionButton {
                objectName: "copyTranslation"
                Layout.alignment: Qt.AlignRight
                visible: !!ocr.translated
                leadingGlyph: "clipboard"
                text: translation.selectedText ? Tr.t("shotOcr.copyTranslatedFragment") : Tr.t("shotOcr.copyTranslation")
                onClicked: {
                    Quickshell.clipboardText = translation.selectedText || translation.text;
                    pane.copied();
                }
            }
            Text {
                Layout.fillWidth: true
                text: ocr.error || Tr.t("shotOcr.textCtrlCSelection")
                color: ocr.error ? Tokens.warning : Tokens.muted
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.caption
                wrapMode: Text.Wrap
            }
            RowLayout {
                ActionButton {
                    objectName: "ocrRetry"
                    text: Tr.t("shotOcr.recognize")
                    enabled: !ocr.busy && !ocr.translating
                    onClicked: ocr.models.length ? ocr.recognize() : ocr.discover()
                }
                Item { Layout.fillWidth: true }
                ActionButton {
                    objectName: "ocrCopy"
                    text: result.selectedText ? Tr.t("shotOcr.copyFragment") : ocr.translated ? Tr.t("shotOcr.copySource") : Tr.t("shotOcr.copyAll")
                    leadingGlyph: "clipboard"
                    enabled: !ocr.busy && !ocr.translating && !!result.text
                    selected: true
                    onClicked: pane.copyResult()
                }
            }
        }
    }
}
