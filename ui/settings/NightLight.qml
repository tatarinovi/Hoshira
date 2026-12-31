pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
    spacing: 16

    SettingsGroup {
        heading: ""
        icon: "night_light"
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Glyph { kind: "night_light"; size: 18; ink: Tokens.muted }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                PageText { heading: true; text: Tr.t("common.filterScreen") }
                PageText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: page.stateNow.error ? Tokens.warning : Tokens.muted
                    text: page.stateNow.error || page.link.nightStatus
                }
            }
            QuickSwitch {
                objectName: "night-toggle"
                text: Tr.t("common.nightLight")
                checkedState: !!page.stateNow.active
                onClicked: page.link.toggleNightLight()
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: page.stateNow.applied === true && !!text
            wrapMode: Text.Wrap
            text: page.stateNow.backend === "shader" && !page.mono
                ? Tr.t("nightLight.unavailableUmbrielOnNight")
                : page.stateNow.backend === "ctm" && page.mono
                    ? Tr.t("nightLight.filterBiriCtm")
                    : ""
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [["warm", Tr.t("common.warm")], ["mono", Tr.t("common.grayscale")]]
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
                PageText { text: Tr.t("common.temperature"); color: Tokens.text; font.pixelSize: Tokens.body; Layout.fillWidth: true }
                PageText {
                    text: temperature.value + Tr.t("common.kelvin")
                    font.family: Tokens.numberFont
                    font.pixelSize: Tokens.body
                    color: Tokens.text
                }
                ResetButton {
                    field: temperature.Accessible.name
                    hint: Tr.t("nightLight.value4500")
                    enabled: page.kelvin !== 4500
                    onClicked: page.link.setOption("night_kelvin", 4500)
                }
            }
            LevelSlider {
                id: temperature
                objectName: "night-temperature"
                Accessible.name: Tr.t("common.temperature")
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
                PageText { text: Tr.t("nightLight.warmer") }
                Item { Layout.fillWidth: true }
                PageText { text: Tr.t("nightLight.neutral") }
            }
            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 8
                spacing: 8
                Repeater {
                    model: [[3000, Tr.t("nightLight.amber")], [4500, Tr.t("common.warm")], [5600, Tr.t("nightLight.slightlyYellow")]]
                    ActionButton {
                        required property var modelData
                        objectName: "night-" + modelData[0]
                        text: modelData[1] + " · " + modelData[0] + Tr.t("common.kelvin")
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
            spacing: 8
            Glyph { kind: "clock"; size: 18; ink: Tokens.muted }
            PageText { Layout.fillWidth: true; heading: true; text: Tr.t("common.scheduled") }
            QuickSwitch {
                objectName: "night-schedule"
                text: Tr.t("common.scheduled")
                checkedState: page.scheduled
                onClicked: page.link.setOption("night_mode", page.scheduled ? "off" : "schedule")
            }
        }
        RowLayout {
            visible: page.scheduled
            Repeater {
                model: [[Tr.t("common.from"), "night_start", 1200], [Tr.t("common.until"), "night_end", 420]]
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
                        Accessible.name: row.modelData[0] + Tr.t("common.clockMinutes")
                        text: row.formatted
                        maximumLength: 5
                        validator: RegularExpressionValidator { regularExpression: /([01][0-9]|2[0-3]):[0-5][0-9]/ }
                        readonly property int candidate: acceptableInput ? Number(text.slice(0, 2)) * 60 + Number(text.slice(3)) : -1
                        readonly property bool valid: acceptableInput && candidate !== row.other
                        color: valid ? Tokens.text : Tokens.warning
                        Hint {
                            showing: clock.activeFocus && clock.acceptableInput && !clock.valid
                            text: Tr.t("nightLight.differentTimes")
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
                        hint: row.other === row.modelData[2] ? Tr.t("common.resetTime") : Tr.t("common.defaultValue")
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
            title: Tr.t("nightLight.smoothTransition")
            minimum: 0; maximum: 60; step: 5; suffix: Tr.t("common.minutes")
            current: page.prefs.night_transition ?? 30
            resetValue: 30
            onEdited: value => page.link.setOption("night_transition", value)
        }
        PageText {
            Layout.fillWidth: true
            visible: page.scheduled
            wrapMode: Text.Wrap
            text: Tr.t("nightLight.timeSelectionUntilSwitch")
        }
        ActionButton {
            objectName: "night-resume"
            visible: !!page.stateNow.override
            text: Tr.t("nightLight.return")
            onClicked: page.link.send({v: 1, op: "night_light", action: "resume"})
        }
    }
}
