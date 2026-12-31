pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../modules/naomi"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    readonly property string outfit: prefs.naomi_outfit ?? "cargo"
    readonly property string upper: prefs.naomi_upper ?? "top"
    readonly property int previewHeight: (width < 570 ? 164 : 192) - 6 * Math.max(0, Tokens.delta)
    readonly property string title: Tr.t("common.outfit")
    spacing: Math.max(6, Tokens.gap)

    SettingToggle {
        id: base
        text: Tr.t("common.baseOutfit")
        current: page.prefs.naomi_base ?? false
        onEdited: value => page.link.setOption("naomi_base", value)
    }
    Rectangle {
        visible: base.current
        Layout.fillWidth: true
        Layout.rightMargin: 44
        implicitHeight: page.previewHeight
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
            text: Tr.t("naomiSettings.disableBaseOutfit")
        }
    }
    RowLayout {
        visible: !base.current
        enabled: visible
        Layout.fillWidth: true
        spacing: 12
        Repeater {
            model: [["cargo", Tr.t("naomiSettings.cargo")], ["iris", Tr.t("naomiSettings.iris")]]
            ActionButton {
                id: option
                required property var modelData
                readonly property string key: modelData[0]
                readonly property string detail: key === "iris" ? Tr.t("naomiSettings.haoriSkirt")
                    : page.upper === "tank" ? Tr.t("naomiSettings.tankShorts") : Tr.t("naomiSettings.topShorts")
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: page.previewHeight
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
                        Glyph { anchors.centerIn: parent; kind: "check"; size: 16; ink: Tokens.accentInk }
                    }
                }
            }
        }
        ResetButton {
            field: Tr.t("naomiSettings.outfit")
            enabled: page.outfit !== "cargo"
            hint: Tr.t("naomiSettings.cargo")
            onClicked: page.link.setOption("naomi_outfit", "cargo")
        }
    }
    RowLayout {
        id: upperRow
        readonly property string title: Tr.t("naomiSettings.upper")
        visible: !base.current && page.outfit === "cargo"
        enabled: visible
        Layout.fillWidth: true
        spacing: 12
        PageText {
            Layout.fillWidth: true
            text: upperRow.title
            color: Tokens.text
            font.pixelSize: Tokens.body
        }
        Row {
            spacing: 8
            Repeater {
                model: [["top", Tr.t("naomiSettings.top")], ["tank", Tr.t("naomiSettings.tank")]]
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
            hint: Tr.t("naomiSettings.top")
            onClicked: page.link.setOption("naomi_upper", "top")
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: width < 580 ? 1 : 2
        columnSpacing: 20
        rowSpacing: 4
        SettingToggle {
            id: catEars
            Layout.preferredWidth: 1
            text: Tr.t("common.ears")
            current: page.prefs.naomi_ears ?? true
            resetValue: true
            onEdited: value => page.link.setOption("naomi_ears", value)
        }
        SettingToggle {
            id: accessory
            Layout.preferredWidth: 1
            text: Tr.t("common.headphones")
            current: page.prefs.naomi_headphones ?? false
            onEdited: value => page.link.setOption("naomi_headphones", value)
        }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        visible: accessory.current
        text: Tr.t("naomiSettings.headphonesHint")
    }
}
