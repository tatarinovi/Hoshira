pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../layout"
import "../services"
import "../services/KeyboardLayouts.js" as Layouts

PanelPopup {
    id: menu
    required property CoreLink link
    readonly property var names: link.desktop?.keyboard_layouts ?? []
    readonly property bool nextOnly: Layouts.nextOnly(link)
    readonly property int nextIndex: Layouts.nextIndex(link.desktop)
    width: Math.min(290 + Tokens.delta * 12, parent.Screen.width - 24)
    padding: 10
    height: body.implicitHeight + 2 * padding
    function choose(index: int): void {
        Layouts.choose(link, index);
        close();
    }
    function settings(): void {
        close();
        link.openKeyboardSettings();
    }
    contentItem: ColumnLayout {
        id: body
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                text: Tr.t("common.layout")
                color: Tokens.text
                font.family: Tokens.headingFont
                font.pixelSize: Tokens.subtitle
                font.weight: Font.DemiBold
            }
            PanelIcon {
                visible: !menu.link.umbriel
                glyph: "settings"
                text: Tr.t("keyboardMenu.configureLayouts")
                onClicked: menu.settings()
            }
        }
        Repeater {
            model: menu.names
            ActionButton {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                visible: !menu.nextOnly || selected || index === menu.nextIndex
                enabled: menu.link.ready && !menu.link.needsUpdate && menu.nextIndex >= 0
                text: menu.nextOnly && index === menu.nextIndex ? Tr.t("keyboardMenu.next") + modelData : modelData
                selected: menu.link.desktop?.keyboard_index === index
                trailingGlyph: selected ? "check" : ""
                onClicked: menu.choose(index)
            }
        }
    }
}
