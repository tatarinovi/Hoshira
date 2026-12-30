pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    readonly property var stateNow: link.nightLight
    readonly property bool scheduled: prefs.night_mode === "schedule"
    readonly property bool mono: prefs.night_filter === "mono"
    readonly property int kelvin: prefs.night_kelvin ?? 4500
    enabled: link.ready && !link.needsUpdate
    spacing: 12

    SettingsGroup {
        heading: ""
        icon: "night_light"
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Glyph { kind: "night_light"; ink: Tokens.accent }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                PageText { heading: true; text: "Фильтр экрана" }
                PageText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: page.stateNow.error ? Tokens.warning : Tokens.muted
                    text: page.stateNow.error || page.link.nightStatus
                }
            }
            QuickSwitch {
                objectName: "night-toggle"
                text: "Ночной свет"
                checkedState: !!page.stateNow.active
                onClicked: page.link.toggleNightLight()
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: page.stateNow.applied === true && !!text
            wrapMode: Text.Wrap
            text: page.stateNow.backend === "shader" && !page.mono
                ? "Гамма недоступна, используется экранный эффект Umbriel. Если включён другой ночной фильтр, цвета могут стать теплее выбранных."
                : page.stateNow.backend === "ctm" && page.mono
                    ? "Используется аппаратный фильтр Biri (CTM). Пока он активен, переключайте оттенки серого только в Hoshira."
                    : ""
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Repeater {
                model: [["warm", "Тёплый"], ["mono", "Оттенки серого"]]
                NightLightSample {
                    required property var modelData
                    objectName: "night-" + modelData[0]
                    text: modelData[1]
                    mono: modelData[0] === "mono"
                    kelvin: temperature.value
                    selected: mono === page.mono
                    onClicked: if (!selected) page.link.setOption("night_filter", modelData[0])
                }
            }
        }
        ColumnLayout {
            visible: !page.mono
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                PageText { text: "Температура белого"; color: Tokens.text; font.pixelSize: Tokens.body; Layout.fillWidth: true }
                PageText {
                    text: temperature.value + " К"
                    font.family: Tokens.numberFont
                    font.pixelSize: Tokens.body
                    color: Tokens.accent
                }
                ResetButton {
                    field: temperature.Accessible.name
                    hint: "4500 К"
                    enabled: page.kelvin !== 4500
                    onClicked: page.link.setOption("night_kelvin", 4500)
                }
            }
            LevelSlider {
                id: temperature
                objectName: "night-temperature"
                Accessible.name: "Температура белого"
                Layout.fillWidth: true
                from: 2500
                to: 6500
                stepSize: 100
                snapMode: LevelSlider.SnapAlways
                value: page.kelvin
                onMoved: if (!pressed) page.link.setOption("night_kelvin", value)
                onPressedChanged: if (!pressed && value !== page.kelvin) page.link.setOption("night_kelvin", value)
                background: Rectangle {
                    x: temperature.leftPadding
                    y: (temperature.height - height) / 2
                    width: temperature.availableWidth
                    height: 8
                    radius: height / 2
                    border.width: Tokens.light ? 1 : 0
                    border.color: Qt.alpha(Tokens.text, 0.15)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#ff9f45" }
                        GradientStop { position: 0.5; color: "#ffdbbd" }
                        GradientStop { position: 1; color: "white" }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                PageText { text: "Теплее" }
                Item { Layout.fillWidth: true }
                PageText { text: "Нейтральнее" }
            }
            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 6
                Repeater {
                    model: [[3000, "Янтарный"], [4500, "Тёплый"], [5600, "Слегка жёлтый"]]
                    ActionButton {
                        required property var modelData
                        objectName: "night-" + modelData[0]
                        text: modelData[1] + " · " + modelData[0] + " К"
                        selected: temperature.value === modelData[0]
                        onClicked: page.link.setOption("night_kelvin", modelData[0])
                    }
                }
            }
        }
    }

    SettingsGroup {
        heading: ""
        icon: "clock"
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Glyph { kind: "clock"; ink: Tokens.accent }
            PageText { Layout.fillWidth: true; heading: true; text: "По расписанию" }
            QuickSwitch {
                objectName: "night-schedule"
                text: "По расписанию"
                checkedState: page.scheduled
                onClicked: page.link.setOption("night_mode", page.scheduled ? "off" : "schedule")
            }
        }
        RowLayout {
            visible: page.scheduled
            Repeater {
                model: [["С", "night_start", 1200], ["До", "night_end", 420]]
                RowLayout {
                    id: row
                    required property var modelData
                    readonly property int minutes: page.prefs[modelData[1]] ?? modelData[2]
                    readonly property int other: modelData[1] === "night_start"
                        ? page.prefs.night_end ?? 420 : page.prefs.night_start ?? 1200
                    readonly property string formatted: String(Math.floor(minutes / 60)).padStart(2, "0")
                        + ":" + String(minutes % 60).padStart(2, "0")
                    PageText { text: row.modelData[0] }
                    Field {
                        id: clock
                        objectName: row.modelData[1]
                        Layout.preferredWidth: 96
                        Accessible.name: row.modelData[0] + " · часы и минуты"
                        text: row.formatted
                        maximumLength: 5
                        validator: RegularExpressionValidator { regularExpression: /([01][0-9]|2[0-3]):[0-5][0-9]/ }
                        readonly property int candidate: acceptableInput ? Number(text.slice(0, 2)) * 60 + Number(text.slice(3)) : -1
                        readonly property bool valid: acceptableInput && candidate !== row.other
                        color: valid ? Tokens.text : Tokens.warning
                        Hint {
                            showing: clock.activeFocus && clock.acceptableInput && !clock.valid
                            text: "Начало и конец должны различаться"
                        }
                        onActiveFocusChanged: if (!activeFocus && !valid) text = Qt.binding(() => row.formatted)
                        onEditingFinished: {
                            if (valid && candidate !== row.minutes)
                                page.link.setOption(row.modelData[1], candidate);
                            text = Qt.binding(() => row.formatted);
                        }
                    }
                    ResetButton {
                        field: clock.Accessible.name
                        enabled: row.minutes !== row.modelData[2]
                        hint: row.other === row.modelData[2] ? "Сбросить оба времени" : "По умолчанию"
                        onClicked: {
                            if (row.other === row.modelData[2])
                                page.link.send({v: 1, op: "set", key: "preferences", value: {night_start: 1200, night_end: 420}});
                            else page.link.setOption(row.modelData[1], row.modelData[2]);
                        }
                    }
                }
            }
        }
        SettingRange {
            visible: page.scheduled && !page.mono
            title: "Плавный переход"
            minimum: 0; maximum: 60; step: 5; suffix: " мин"
            current: page.prefs.night_transition ?? 30
            resetValue: 30
            onEdited: value => page.link.setOption("night_transition", value)
        }
        PageText {
            Layout.fillWidth: true
            visible: page.scheduled
            wrapMode: Text.Wrap
            text: "Время местное. Ручное переключение действует до следующего включения или выключения по расписанию."
        }
        ActionButton {
            objectName: "night-resume"
            visible: !!page.stateNow.override
            text: "Вернуться к расписанию"
            onClicked: page.link.send({v: 1, op: "night_light", action: "resume"})
        }
    }
}
