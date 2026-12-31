pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../services"
import "../design"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    property bool confirmStop: false
    onPrefsChanged: if (!prefs.clipboard_history) confirmStop = false
    Keys.onEscapePressed: event => {
        event.accepted = confirmStop;
        if (confirmStop) {
            confirmStop = false;
            history.focusControl();
        }
    }
    onVisibleChanged: if (!visible) confirmStop = false
    spacing: 16
    SettingsGroup {
        heading: Tr.t("common.screenshots")
        icon: "capture"
        description: page.prefs.shot_color ? "" : Tr.t("toolsSettings.defaultMarkupColor")
        SettingChoices {
            title: Tr.t("toolsSettings.thickness")
            current: page.prefs.shot_weight ?? 3
            options: [[3,"3 px"],[5,"5 px"],[8,"8 px"]]
            onChosen: value => page.link.setOption("shot_weight",value)
        }
        PaletteRow {
            title: Tr.t("toolsSettings.color")
            current: page.prefs.shot_color || String(Tokens.accent)
            colors: ["#ffffff","#15151a","#ff565e","#ffc252","#47da94","#62aeff"]
            resetColor: ""
            isDefault: !page.prefs.shot_color
            onChosen: hex => page.link.setOption("shot_color",hex)
        }
    }
    SettingsGroup {
        heading: Tr.t("common.recordingScreen")
        icon: "record"
        description: Tr.t("toolsSettings.mp4")
        GridLayout {
            Layout.fillWidth: true
            enabled: page.link.ready && !page.link.needsUpdate
            columns: width >= 500 + 20 * Tokens.delta ? 2 : 1
            columnSpacing: 24
            rowSpacing: Tokens.gap
            SettingChoices {
                title: Tr.t("common.formatVideo")
                current: page.prefs.recording?.format ?? "mkv"
                options: [["mkv","MKV"],["mp4","MP4"],["webm","WebM"]]
                onChosen: value => page.link.setOption("recording", {format: value})
            }
            SettingChoices {
                title: Tr.t("common.frequencyFps")
                current: page.prefs.recording?.fps ?? 30
                initial: 30
                options: [[24,"24"],[30,"30"],[60,"60"]]
                onChosen: value => page.link.setOption("recording", {fps: value})
            }
        }
        RowLayout {
            Layout.fillWidth: true
            PageText { Layout.fillWidth: true; text: Tr.t("toolsSettings.limit") }
            Field {
                id: limit
                Accessible.name: Tr.t("toolsSettings.limit")
                Layout.preferredWidth: 92
                font.family: Tokens.numberFont
                maximumLength: 4
                validator: IntValidator { bottom: 1; top: 2000 }
                text: String(page.prefs.attachment_limit_mb ?? 20)
                color: acceptableInput ? Tokens.text : Tokens.warning
                onEditingFinished: {
                    if (acceptableInput && Number(text) !== page.prefs.attachment_limit_mb)
                        page.link.setOption("attachment_limit_mb", Number(text));
                    text = Qt.binding(() => String(page.prefs.attachment_limit_mb ?? 20));
                }
            }
            ResetButton {
                field: Tr.t("common.limit")
                enabled: (page.prefs.attachment_limit_mb ?? 20) !== 20
                onClicked: page.link.setOption("attachment_limit_mb", 20)
            }
        }
    }
    SettingsGroup {
        objectName: "sharingPrivacy"
        heading: page.link.umbriel ? Tr.t("common.privacy") : Tr.t("common.sharingPrivacy")
        icon: "shield"
        enabled: page.link.ready && !page.link.needsUpdate
        description: page.link.umbriel
            ? Tr.t("toolsSettings.umbrielHidingWithout")
            : Tr.t("toolsSettings.singleScreenDataOnly")
        SettingToggle {
            text: page.link.umbriel ? Tr.t("toolsSettings.hideSelectedData") : Tr.t("toolsSettings.autoEnable")
            current: page.prefs.privacy?.enabled ?? true
            resetValue: true
            onEdited: value => page.link.setOption("privacy", {enabled:value})
        }
        Repeater {
            model: [
                ["notifications", Tr.t("toolsSettings.notifications")],
                ["clipboard", Tr.t("toolsSettings.clipboard")],
                ["calendar", Tr.t("toolsSettings.calendar")],
                ["notes", Tr.t("toolsSettings.notes")],
                ["naomi", Tr.t("toolsSettings.naomi")]
            ]
            SettingToggle {
                required property var modelData
                enabled: page.prefs.privacy?.enabled ?? true
                text: modelData[1]
                current: page.prefs.privacy?.[modelData[0]] ?? true
                resetValue: true
                onEdited: value => page.link.setOption("privacy", {[modelData[0]]:value})
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            objectName: "privacySummary"
            text: page.link.privacySummary
            color: !page.link.privacyActive ? Tokens.muted : page.link.privacyConfigured ? Tokens.accent : Tokens.warning
        }
    }
    SettingsGroup {
        heading: Tr.t("common.clipboard")
        icon: "clipboard"
        description: Tr.t("toolsSettings.until50History")
        enabled: page.link.ready && !page.link.needsUpdate
        SettingToggle {
            id: history
            objectName: "recordClipboard"
            text: Tr.t("common.recordHistory")
            current: !!page.prefs.clipboard_history
            onEdited: state => {
                if (state) page.link.setOption("clipboard_history", true);
                else {
                    page.confirmStop = true;
                    cancelStop.forceActiveFocus(Qt.TabFocusReason);
                }
            }
        }
        PageText {
            visible: page.confirmStop
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("common.confirmDisableClipboard")
        }
        RowLayout {
            visible: page.confirmStop
            spacing: Tokens.gap
            ActionButton {
                id: cancelStop
                objectName: "cancelStopClipboard"
                text: Tr.t("common.cancel")
                onClicked: {
                    page.confirmStop = false;
                    history.focusControl();
                }
            }
            ActionButton {
                objectName: "confirmStopClipboard"
                text: Tr.t("common.disableAndDelete")
                onClicked: {
                    page.confirmStop = false;
                    page.link.setOption("clipboard_history", false);
                    history.focusControl();
                }
            }
        }
    }
}
