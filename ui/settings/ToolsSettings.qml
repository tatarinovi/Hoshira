pragma ComponentBehavior: Bound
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
        heading: "Скриншотер"
        icon: "capture"
        description: page.prefs.shot_color ? "" : "По умолчанию разметка использует цвет акцента"
        SettingChoices {
            title: "Толщина разметки"
            current: page.prefs.shot_weight ?? 3
            options: [[3,"3 px"],[5,"5 px"],[8,"8 px"]]
            onChosen: value => page.link.setOption("shot_weight",value)
        }
        PaletteRow {
            title: "Цвет разметки"
            current: page.prefs.shot_color || String(Tokens.accent)
            colors: ["#ffffff","#15151a","#ff565e","#ffc252","#47da94","#62aeff"]
            resetColor: ""
            isDefault: !page.prefs.shot_color
            onChosen: hex => page.link.setOption("shot_color",hex)
        }
    }
    SettingsGroup {
        heading: "Запись экрана"
        icon: "record"
        description: "Сжатие сохраняет копию в MP4 и оставляет оригинал"
        GridLayout {
            Layout.fillWidth: true
            enabled: page.link.ready && !page.link.needsUpdate
            columns: width >= 500 + 20 * Tokens.delta ? 2 : 1
            columnSpacing: 24
            rowSpacing: Tokens.gap
            SettingChoices {
                title: "Формат видео"
                current: page.prefs.recording?.format ?? "mkv"
                options: [["mkv","MKV"],["mp4","MP4"],["webm","WebM"]]
                onChosen: value => page.link.setOption("recording", {format: value})
            }
            SettingChoices {
                title: "Частота кадров (FPS)"
                current: page.prefs.recording?.fps ?? 30
                initial: 30
                options: [[24,"24"],[30,"30"],[60,"60"]]
                onChosen: value => page.link.setOption("recording", {fps: value})
            }
        }
        RowLayout {
            Layout.fillWidth: true
            PageText { Layout.fillWidth: true; text: "Лимит вложения, МБ" }
            Field {
                id: limit
                Accessible.name: "Лимит вложения, МБ"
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
                field: "Лимит вложения"
                enabled: (page.prefs.attachment_limit_mb ?? 20) !== 20
                onClicked: page.link.setOption("attachment_limit_mb", 20)
            }
        }
    }
    SettingsGroup {
        objectName: "sharingPrivacy"
        heading: page.link.umbriel ? "Приватность" : "Приватность при демонстрации"
        icon: "shield"
        enabled: page.link.ready && !page.link.needsUpdate
        description: page.link.umbriel
            ? "Umbriel не сообщает о трансляциях. Скрытие действует и без демонстрации. Выбор категорий общий для всех сеансов."
            : "Если известен один транслируемый экран, данные скрываются только на нём. Иначе — на всех экранах."
        SettingToggle {
            text: page.link.umbriel ? "Скрывать выбранные данные" : "Включать автоматически"
            current: page.prefs.privacy?.enabled ?? true
            resetValue: true
            onEdited: value => page.link.setOption("privacy", {enabled:value})
        }
        Repeater {
            model: [
                ["notifications", "Скрывать уведомления и их прогресс"],
                ["clipboard", "Скрывать историю буфера обмена"],
                ["calendar", "Скрывать события и ссылки на встречи"],
                ["notes", "Скрывать текст заметок"],
                ["naomi", "Скрывать Наоми"]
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
        heading: "Буфер обмена"
        icon: "clipboard"
        description: "До 50 записей в памяти. Перезапуск оболочки очищает историю."
        enabled: page.link.ready && !page.link.needsUpdate
        SettingToggle {
            id: history
            objectName: "recordClipboard"
            text: "Записывать историю"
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
            text: "Отключить запись и удалить всю историю, включая закреплённые записи?"
        }
        RowLayout {
            visible: page.confirmStop
            spacing: Tokens.gap
            ActionButton {
                id: cancelStop
                objectName: "cancelStopClipboard"
                text: "Отмена"
                onClicked: {
                    page.confirmStop = false;
                    history.focusControl();
                }
            }
            ActionButton {
                objectName: "confirmStopClipboard"
                text: "Отключить и удалить"
                onClicked: {
                    page.confirmStop = false;
                    page.link.setOption("clipboard_history", false);
                    history.focusControl();
                }
            }
        }
    }
}
