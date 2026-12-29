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
    readonly property string outfit: prefs.naomi_outfit ?? "cargo"
    readonly property string upper: prefs.naomi_upper ?? "top"
    readonly property string output: prefs.naomi_output ?? ""
    readonly property var connected: Quickshell.screens.map(screen => screen.name).filter(Boolean)
    readonly property bool missing: !!output && !connected.includes(output)
    enabled: link.ready && !link.needsUpdate
    spacing: 16

    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: clothing.inset
        Layout.rightMargin: clothing.inset
        spacing: 4
        RowLayout {
            id: appearance
            Layout.fillWidth: true
            spacing: page.width < 610 ? 6 : 14
            SettingToggle {
                Layout.preferredWidth: 210
                spacing: appearance.spacing
                text: "Показывать Наоми"
                current: page.prefs.naomi_enabled ?? false
                onEdited: value => page.link.setOption("naomi_enabled", value)
            }
            SettingToggle {
                id: catEars
                Layout.preferredWidth: 136
                spacing: appearance.spacing
                text: "Ушки"
                current: page.prefs.naomi_ears ?? true
                resetValue: true
                onEdited: value => page.link.setOption("naomi_ears", value)
            }
            SettingToggle {
                id: accessory
                Layout.preferredWidth: 178
                spacing: appearance.spacing
                text: "Наушники"
                current: page.prefs.naomi_headphones ?? false
                onEdited: value => page.link.setOption("naomi_headphones", value)
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Наоми надевает наушники под музыку и снимает через 1,8 с паузы."
        }
        PageText {
            visible: page.link.umbriel && page.link.conceals("naomi", "")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Tokens.warning
            text: "Приватность скрывает Наоми постоянно. В Umbriel Hoshira не определяет трансляции. Чтобы вернуть персонажа, включите «Показывать Наоми» и отключите скрытие. Изменение действует во всех сеансах, в том числе при трансляции."
        }
        ActionButton {
            visible: page.link.umbriel && page.link.conceals("naomi", "")
            text: "Отключить скрытие Наоми"
            onClicked: page.link.setOption("privacy", {naomi:false})
        }
        ActionButton {
            visible: !!page.prefs.naomi_hidden_until
            text: "Вернуть Наоми"
            leadingGlyph: "reset"
            onClicked: page.link.naomiChat.restore()
        }
    }

    SettingsGroup {
        id: clothing
        readonly property int previewHeight: (page.width < 610 ? 164 : 192) - 6 * Math.max(0, Tokens.delta)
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
                ears: catEars.current
                headphones: accessory.current
                portrait: true
                Accessible.ignored: true
            }
            PageText {
                anchors { left: portrait.right; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                wrapMode: Text.Wrap
                text: "Выключите базовый образ, чтобы вернуть выбранную одежду и обувь."
            }
        }
        RowLayout {
            visible: !base.current
            enabled: visible
            Layout.fillWidth: true
            spacing: 14
            Repeater {
                model: [["cargo", "Карго"], ["iris", "Ирис"]]
                ActionButton {
                    id: option
                    required property var modelData
                    readonly property string key: modelData[0]
                    readonly property string detail: key === "iris" ? "Хаори и юбка"
                        : page.upper === "tank" ? "Майка и шорты" : "Топ и шорты"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: clothing.previewHeight
                    padding: 8
                    text: modelData[1]
                    selected: page.outfit === key
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: selected
                    Accessible.description: detail
                    onClicked: if (!selected) page.link.setOption("naomi_outfit", key)
                    background: HoverFill {
                        radius: Tokens.radius
                        targetColor: option.down ? Tokens.selected : option.selected ? Tokens.panelSelection
                            : option.hovered ? Tokens.hover : Tokens.surface
                        border.width: option.visualFocus ? 3 : option.selected ? 2 : 1
                        border.color: option.selected || option.visualFocus ? Tokens.accent : Tokens.divider
                    }
                    contentItem: Item {
                        NaomiLook {
                            id: mannequin
                            objectName: "naomiPreview-" + option.key
                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                            width: parent.width * 0.43
                            garment: option.key === "cargo" ? page.upper : option.key
                            ears: catEars.current
                            headphones: accessory.current
                            Accessible.ignored: true
                        }
                        Column {
                            anchors {
                                left: mannequin.right; leftMargin: Tokens.gap
                                right: parent.right; verticalCenter: parent.verticalCenter
                            }
                            spacing: 4
                            PageText {
                                width: parent.width
                                text: option.text
                                heading: true
                                Accessible.ignored: true
                            }
                            PageText {
                                width: parent.width
                                text: option.detail
                                wrapMode: Text.Wrap
                                Accessible.ignored: true
                            }
                        }
                        Rectangle {
                            visible: option.selected
                            anchors { right: parent.right; top: parent.top; margins: 4 }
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
                field: "Комплект"
                enabled: page.outfit !== "cargo"
                hint: "Карго"
                onClicked: page.link.setOption("naomi_outfit", "cargo")
            }
        }
        RowLayout {
            id: upperRow
            readonly property string title: "Верх"
            visible: !base.current && page.outfit === "cargo"
            enabled: visible
            Layout.fillWidth: true
            spacing: 14
            PageText {
                Layout.fillWidth: true
                text: upperRow.title
                color: Tokens.text
                font.pixelSize: Tokens.body
            }
            Row {
                spacing: 6
                Repeater {
                    model: [["top", "Топ"], ["tank", "Майка"]]
                    ActionButton {
                        required property var modelData
                        text: modelData[1]
                        selected: page.upper === modelData[0]
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: selected
                        onClicked: if (!selected) page.link.setOption("naomi_upper", modelData[0])
                    }
                }
            }
            ResetButton {
                field: upperRow.title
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
            text: page.link.umbriel ? "Скрывать Наоми на всех экранах" : "Скрывать при демонстрации экрана"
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
            text: page.link.umbriel ? "Приватность отключена в разделе «Инструменты»."
                : "В разделе «Инструменты» отключена приватность при демонстрации."
        }
        SettingToggle {
            text: "Скрывать в полноэкранном режиме"
            current: page.prefs.naomi_hide_fullscreen ?? true
            resetValue: true
            onEdited: value => page.link.setOption("naomi_hide_fullscreen", value)
        }
    }
    NaomiCommunication { link: page.link }
}
