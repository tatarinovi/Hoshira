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
    description: "Подготовьте образ для 3D. Наоми 2.5D на рабочем столе не изменится."
    enabled: !!profile

    GridLayout {
        Layout.fillWidth: true
        columns: width < 400 + Tokens.delta * 16 ? 2 : 4
        columnSpacing: 8
        rowSpacing: 8
        Repeater {
            model: [["eclipse", "Eclipse"], ["nova", "Nova"], ["lunaria", "Lunaria"], ["afterglow", "Afterglow"]]
            ActionButton {
                id: look
                required property var modelData
                readonly property string key: modelData[0]
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: Math.min(208, Math.max(144, (wardrobe.Window.window?.height ?? 800) * 0.25))
                padding: 6
                text: modelData[1]
                selected: wardrobe.profile?.outfit === key
                Accessible.role: Accessible.RadioButton
                Accessible.checked: selected
                onClicked: if (!selected) wardrobe.link.setOption("naomi_3d", {outfit: key})
                background: HoverFill {
                    radius: Tokens.radius
                    targetColor: look.down ? Tokens.selected : look.selected ? Tokens.panelSelection
                        : look.hovered ? Tokens.hover : Tokens.surface
                    border.width: look.visualFocus ? 3 : look.selected ? 2 : 1
                    border.color: look.selected || look.visualFocus ? Tokens.accent : Tokens.divider
                }
                contentItem: Item {
                    Image {
                        objectName: "naomi3dPreview-" + look.key
                        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: label.top; bottomMargin: 3 }
                        source: "../assets/naomi/wardrobe/" + look.key + ".png"
                        fillMode: Image.PreserveAspectFit
                        mipmap: true
                        Accessible.ignored: true
                    }
                    PageText {
                        id: label
                        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                        text: look.text
                        color: Tokens.text
                        font.weight: look.selected ? Font.DemiBold : Font.Medium
                        Accessible.ignored: true
                    }
                    Rectangle {
                        visible: look.selected
                        anchors { right: parent.right; top: parent.top; margins: 2 }
                        width: 18
                        height: 18
                        radius: 9
                        color: Tokens.accent
                        Glyph { anchors.centerIn: parent; kind: "check"; size: 15; ink: Tokens.accentInk }
                    }
                }
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        ActionButton {
            text: "По расписанию"
            leadingGlyph: selected ? "check" : "clock"
            selected: wardrobe.profile?.outfit === "auto"
            Accessible.role: Accessible.RadioButton
            Accessible.checked: selected
            Accessible.description: schedule.text
            onClicked: if (!selected) wardrobe.link.setOption("naomi_3d", {outfit: "auto"})
        }
        PageText {
            id: schedule
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Eclipse с 07:00 до 22:00, Afterglow с 22:00 до 07:00"
        }
        ResetButton {
            field: "Комплект 3D"
            hint: "Eclipse"
            enabled: wardrobe.profile?.outfit !== "eclipse"
            onClicked: wardrobe.link.setOption("naomi_3d", {outfit: "eclipse"})
        }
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
