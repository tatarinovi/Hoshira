pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "../design"
import "Navigation.js" as Nav

Rectangle {
    id: rail
    required property int section
    signal navigate(int index)
    color: Qt.tint(Tokens.sidebar, Qt.alpha(Tokens.accent, 0.07))
    component RailButton: T.AbstractButton {
        id: button
        required property int page
        required property string iconPath
        required property bool selected
        Layout.alignment: Qt.AlignHCenter
        implicitHeight: Math.min(44, rail.width - 10)
        implicitWidth: implicitHeight
        hoverEnabled: true
        HoverHandler {cursorShape: Qt.PointingHandCursor}
        focusPolicy: Qt.StrongFocus
        Accessible.name: text
        Accessible.selected: selected
        onClicked: rail.navigate(page)
        Hint { showing: button.hovered || button.visualFocus; text: button.text }
        background: HoverFill {
            radius: Tokens.radius
            targetColor: button.selected ? Tokens.panel : button.hovered ? Tokens.hover : "transparent"
            border.width: button.visualFocus ? 1 : 0
            border.color: Tokens.accent
        }
        contentItem: Item {
            Glyph {
                anchors.centerIn: parent
                kind: button.iconPath
                size: 21
                ink: button.selected ? Tokens.accent : Tokens.text
            }
        }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 17
        anchors.bottomMargin: 12
        spacing: 7
        SettingsFox { Layout.alignment: Qt.AlignHCenter; Layout.bottomMargin: 10 }
        Repeater {
            model: Nav.categories
            RailButton {
                id: category
                required property var modelData
                required property int index
                objectName: "category-" + index
                text: index ? modelData[0] : "Главная"
                iconPath: modelData[1]
                page: modelData[2][0]
                selected: rail.section !== 15 && Nav.category(rail.section) === index
            }
        }
        Item { Layout.fillHeight: true }
        RailButton {
            text: "Учётная запись"
            iconPath: "account"
            page: 15
            selected: rail.section === 15
        }
    }
}
