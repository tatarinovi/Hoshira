pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../layout"
import "../services"

PanelPopup {
    id: menu
    required property CoreLink link
    readonly property var names: link.desktop?.keyboard_layouts ?? []
    width: Math.min(290 + Tokens.delta * 12, parent.Screen.width - 24)
    padding: 10
    height: body.implicitHeight + 2 * padding
    function choose(index: int): void {
        if (index !== link.desktop?.keyboard_index)
            link.send({v:1,op:"switch_layout",index:index});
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
                text: "Раскладка"
                color: Tokens.text
                font.family: Tokens.headingFont
                font.pixelSize: Tokens.subtitle
                font.weight: Font.DemiBold
            }
            PanelIcon {
                glyph: "settings"
                text: "Настроить раскладки"
                onClicked: menu.settings()
            }
        }
        Repeater {
            model: menu.names
            ActionButton {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                text: modelData
                selected: menu.link.desktop?.keyboard_index === index
                trailingGlyph: selected ? "check" : ""
                onClicked: menu.choose(index)
            }
        }
    }
}
