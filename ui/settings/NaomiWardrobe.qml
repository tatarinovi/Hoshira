pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: wardrobe
    required property CoreLink link
    readonly property var profile: link.preferences.naomi_3d
    readonly property var accents: [
        ["#d592e2", Tr.t("naomiWardrobe.lilac")], ["#ffa6b9", Tr.t("naomiWardrobe.rose")], ["#97ded1", Tr.t("naomiWardrobe.mint")],
        ["#92bfff", Tr.t("naomiWardrobe.sky")], ["#ffd68d", Tr.t("naomiWardrobe.honey")],
        ["wallpaper", Tr.t("common.fromWallpaper")]
    ]
    readonly property string title: Tr.t("common.wardrobe3d")
    spacing: Math.max(6, Tokens.gap)
    enabled: visible && !!profile

    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: Tr.t("naomiWardrobe.separateOutfits")
    }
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
            text: Tr.t("common.scheduled")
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
            text: Tr.t("naomiWardrobe.eclipse0700Until2200Afterglow22")
        }
        ResetButton {
            field: Tr.t("naomiWardrobe.outfit3D")
            hint: Tr.t("display.exampleStyle")
            enabled: wardrobe.profile?.outfit !== "eclipse"
            onClicked: wardrobe.link.setOption("naomi_3d", {outfit: "eclipse"})
        }
    }
    RowLayout {
        Layout.fillWidth: true
        PageText {
            id: accentTitle
            Layout.fillWidth: true
            text: Tr.t("common.accent3d")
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
                readonly property bool automatic: modelData[0] === "wallpaper"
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
                    objectName: "naomi3dAccent-" + swatch.modelData[0]
                    color: swatch.automatic ? Tokens.wallpaperAccent : swatch.modelData[0]
                    border.color: Tokens.divider
                    Glyph {
                        visible: swatch.selected || swatch.automatic
                        anchors.centerIn: parent
                        size: 15
                        kind: swatch.selected ? "check" : "palette"
                        ink: Tokens.brightness(parent.color) > 0.179 ? "black" : "white"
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
            model: [["ears", Tr.t("common.ears"), false], ["clips", Tr.t("naomiWardrobe.clips"), false],
                    ["headphones", Tr.t("common.headphones"), false], ["ornaments", Tr.t("naomiWardrobe.ornaments"), true]]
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
