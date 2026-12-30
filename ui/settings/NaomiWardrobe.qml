pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

SettingsGroup {
    id: wardrobe
    required property CoreLink link
    readonly property var profile: link.preferences.naomi_3d
    readonly property var accents: [
        ["#d592e2", "Сирень"], ["#ffa6b9", "Роза"], ["#97ded1", "Мята"],
        ["#92bfff", "Небо"], ["#ffd68d", "Мёд"]
    ]
    heading: "Гардероб 3D"
    icon: "palette"
    description: "Здесь можно подготовить образ Наоми для 3D. На рабочем столе останется Наоми 2.5D со своими настройками."
    enabled: !!profile

    SettingChoices {
        title: "Комплект 3D"
        options: [["eclipse", "Eclipse"], ["nova", "Nova"], ["lunaria", "Lunaria"],
                  ["afterglow", "Afterglow"], ["auto", "По расписанию"]]
        current: wardrobe.profile?.outfit
        onChosen: value => wardrobe.link.setOption("naomi_3d", {outfit: value})
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "По расписанию с 07:00 до 22:00 выбран Eclipse, ночью — Afterglow. Бельё всегда остаётся частью образа. В Eclipse и Nova нет шорт."
    }
    RowLayout {
        Layout.fillWidth: true
        PageText {
            id: accentTitle
            Layout.fillWidth: true
            text: "Акцент 3D"
            color: Tokens.text
            font.pixelSize: Tokens.body
        }
        ResetButton {
            field: accentTitle.text
            hint: wardrobe.accents[0][1]
            enabled: wardrobe.profile?.accent !== wardrobe.accents[0][0]
            onClicked: wardrobe.link.setOption("naomi_3d", {accent: wardrobe.accents[0][0]})
        }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: wardrobe.accents
            ActionButton {
                id: swatch
                required property var modelData
                text: modelData[1]
                leftPadding: 34
                selected: wardrobe.profile?.accent === modelData[0]
                Accessible.role: Accessible.RadioButton
                Accessible.checked: selected
                onClicked: if (!selected) wardrobe.link.setOption("naomi_3d", {accent: modelData[0]})
                Rectangle {
                    anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                    width: 18
                    height: 18
                    radius: 9
                    color: swatch.modelData[0]
                    border.color: Tokens.divider
                    Glyph {
                        visible: swatch.selected
                        anchors.centerIn: parent
                        size: 15
                        kind: "check"
                        ink: "black"
                    }
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: width < 580 ? 1 : 2
        columnSpacing: 20
        rowSpacing: 4
        Repeater {
            model: [["ears", "Ушки", false], ["clips", "Заколки", false],
                    ["headphones", "Наушники", false], ["ornaments", "Украшения костюма", true]]
            SettingToggle {
                required property var modelData
                Layout.preferredWidth: 1
                text: modelData[1]
                current: wardrobe.profile?.[modelData[0]] ?? false
                resetValue: modelData[2]
                onEdited: value => wardrobe.link.setOption("naomi_3d", {[modelData[0]]: value})
            }
        }
    }
}
