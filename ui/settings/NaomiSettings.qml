pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "../modules/naomi"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    readonly property string upper: prefs.naomi_upper ?? "top"
    readonly property string output: prefs.naomi_output ?? ""
    readonly property var connected: Quickshell.screens.map(screen => screen.name).filter(Boolean)
    readonly property bool missing: !!output && !connected.includes(output)
    enabled: link.ready && !link.needsUpdate
    spacing: 16

    SettingToggle {
        Layout.leftMargin: clothing.inset
        Layout.rightMargin: clothing.inset
        text: "Показывать Наоми"
        current: page.prefs.naomi_enabled ?? false
        onEdited: value => page.link.setOption("naomi_enabled", value)
    }

    SettingsGroup {
        id: clothing
        readonly property int previewHeight: page.width < 610 ? 166 : 192
        heading: "Одежда"
        icon: "palette"
        SettingToggle {
            id: base
            text: "Базовый образ"
            current: page.prefs.naomi_base ?? false
            onEdited: value => page.link.setOption("naomi_base", value)
        }
        Rectangle {
            visible: base.current
            Layout.fillWidth: true
            Layout.rightMargin: 44
            implicitHeight: clothing.previewHeight
            radius: Tokens.radius
            color: Tokens.surface
            border.color: Tokens.divider
            NaomiLook {
                id: portrait
                objectName: "naomiPreview-base"
                anchors { top: parent.top; bottom: parent.bottom; margins: 2 }
                width: parent.width / 2
                garment: "base"
                portrait: true
                Accessible.ignored: true
            }
            PageText {
                anchors { left: portrait.right; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                wrapMode: Text.Wrap
                text: "Наоми в белье без аксессуаров. Выключите базовый образ, чтобы вернуть выбранную одежду."
            }
        }
        RowLayout {
            visible: !base.current
            enabled: visible
            Layout.fillWidth: true
            spacing: 14
            Repeater {
                model: [["top", "Топ"], ["tank", "Майка"]]
                ActionButton {
                    id: option
                    required property var modelData
                    readonly property string key: modelData[0]
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: clothing.previewHeight
                    padding: 2
                    text: modelData[1]
                    selected: page.upper === key
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: selected
                    onClicked: if (!selected) page.link.setOption("naomi_upper", key)
                    background: HoverFill {
                        radius: Tokens.radius
                        targetColor: option.down ? Tokens.selected : option.selected ? Tokens.panelSelection
                            : option.hovered ? Tokens.hover : Tokens.surface
                        border.width: option.visualFocus ? 3 : option.selected ? 2 : 1
                        border.color: option.selected || option.visualFocus ? Tokens.accent : Tokens.divider
                    }
                    contentItem: Item {
                        NaomiLook {
                            objectName: "naomiPreview-" + option.key
                            anchors.fill: parent
                            garment: option.key
                            portrait: true
                            Accessible.ignored: true
                        }
                        PageText {
                            anchors { left: parent.left; top: parent.top; topMargin: 10; leftMargin: 6 }
                            text: option.text
                            color: Tokens.text
                            font.pixelSize: Tokens.body
                            font.weight: option.selected ? Font.DemiBold : Font.Medium
                            Accessible.ignored: true
                        }
                        Rectangle {
                            visible: option.selected
                            anchors { right: parent.right; top: parent.top; topMargin: 10; rightMargin: 6 }
                            width: 20
                            height: 20
                            radius: 10
                            color: Tokens.accent
                            Glyph { anchors.centerIn: parent; kind: "check"; size: 15; ink: Tokens.accentInk }
                        }
                    }
                }
            }
            ResetButton {
                field: clothing.heading
                enabled: page.upper !== "top"
                hint: "Топ"
                onClicked: page.link.setOption("naomi_upper", "top")
            }
        }
    }

    SettingsGroup {
        heading: "Размещение"
        icon: "monitor"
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
}
