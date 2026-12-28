pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    readonly property bool mist: prefs.naomi_model === "mist"
    readonly property string output: prefs.naomi_output ?? ""
    readonly property var connected: Quickshell.screens.map(screen => screen.name).filter(Boolean)
    readonly property bool missing: !!output && !connected.includes(output)
    enabled: link.ready && !link.needsUpdate
    spacing: 16

    SettingsGroup {
        heading: "Размещение"
        icon: "monitor"
        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            ColumnLayout {
                visible: page.width >= 610
                spacing: 4
                Image {
                    objectName: "naomiModelPreview"
                    Layout.preferredHeight: 164
                    Layout.preferredWidth: 110
                    source: page.mist ? "../assets/naomi/mist/standing.png" : "../assets/naomi/street/lean.png"
                    sourceSize.height: 328
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    mipmap: true
                    Accessible.ignored: true
                }
                PageText {
                    objectName: "naomiModelCaption"
                    Layout.alignment: Qt.AlignHCenter
                    text: page.mist ? "Mist" : "Pulse"
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.gap
                SettingToggle {
                    text: "Показывать Наоми"
                    current: page.prefs.naomi_enabled ?? false
                    onEdited: value => page.link.setOption("naomi_enabled", value)
                }
                SettingChoices {
                    objectName: "naomiModel"
                    title: "Модель Наоми"
                    current: page.prefs.naomi_model ?? "pulse"
                    options: [["pulse", "Pulse"], ["mist", "Mist"]]
                    onChosen: value => page.link.setOption("naomi_model", value)
                }
                PageText {
                    objectName: "naomiModelNotice"
                    visible: page.mist
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: "Когда играет музыка, Наоми надевает наушники.\nПоводите курсором над её макушкой, и она улыбнётся."
                }
                SettingChoices {
                    title: "Экран Наоми"
                    current: page.output
                    options: [["", "Активный при включении"]]
                        .concat(page.connected.map(name => [name, name]))
                        .concat(page.missing ? [[page.output, page.output + " · отключён"]] : [])
                    onChosen: name => page.link.setOption("naomi_output", name)
                }
                PageText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: page.missing ? Tokens.warning : Tokens.muted
                    text: page.missing
                        ? "Подключите выбранный монитор или выберите другой."
                        : "При переключении окон Наоми остаётся на выбранном экране."
                }
            }
        }
        SettingRange {
            title: "Размер Наоми"
            minimum: 60
            maximum: 150
            suffix: " %"
            current: page.prefs.naomi_scale ?? 100
            resetValue: 100
            onEdited: value => page.link.setOption("naomi_scale", Math.round(value))
        }
        SettingToggle {
            text: "Скрывать при демонстрации экрана"
            enabled: page.prefs.privacy?.enabled ?? true
            current: page.prefs.privacy?.naomi ?? true
            resetValue: true
            onEdited: value => page.link.setOption("privacy", {naomi:value})
        }
        PageText {
            visible: page.prefs.privacy?.enabled === false
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Tokens.muted
            text: "В разделе «Инструменты» отключена приватность при демонстрации."
        }
        SettingToggle {
            text: "Скрывать в полноэкранном режиме"
            current: page.prefs.naomi_hide_fullscreen ?? true
            resetValue: true
            onEdited: value => page.link.setOption("naomi_hide_fullscreen", value)
        }
    }

    SettingsGroup {
        objectName: "naomiGaze"
        visible: !page.mist
        heading: "Взгляд"
        icon: "mouse"
        description: tracking.current
            ? "Наоми следит за курсором только во время взгляда. Если курсор на другом экране, она пропускает поворот."
            : "При повороте головы Наоми смотрит в сторону рабочей области."
        SettingToggle {
            id: tracking
            text: "Следить за курсором"
            current: page.prefs.naomi_tracking ?? true
            resetValue: true
            onEdited: value => page.link.setOption("naomi_tracking", value)
        }
        SettingRange {
            title: "Интервал между поворотами"
            minimum: 8
            maximum: 60
            suffix: " с"
            current: page.prefs.naomi_glance_seconds ?? 15
            resetValue: 15
            onEdited: value => page.link.setOption("naomi_glance_seconds", Math.round(value))
        }
    }
}
