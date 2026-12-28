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
    readonly property Item current: section === Nav.account ? account
        : categories.count ? categories.itemAt(Nav.category(section)) : null
    Rectangle {
        id: indicator
        objectName: "categoryIndicator"
        visible: !!rail.current
        anchors.horizontalCenter: parent.horizontalCenter
        y: buttons.y + (rail.current?.y ?? 0)
        width: rail.current?.width ?? 0
        height: width
        radius: Tokens.radius
        color: Tokens.panel
        Behavior on y {
            enabled: rail.Window.active && !Tokens.reducedMotion
            NumberAnimation { duration: Tokens.settingsReveal; easing.type: Easing.OutCubic }
        }
    }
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
            targetColor: !button.selected && button.hovered ? Tokens.hover : "transparent"
            border.width: button.visualFocus ? 1 : 0
            border.color: Tokens.accent
        }
        contentItem: Item {
            Glyph {
                anchors.centerIn: parent
                kind: button.iconPath
                size: 21
                ink: button.selected || button.hovered ? Tokens.accent : Tokens.text
                scale: Tokens.reducedMotion ? 1 : button.down ? 0.95 : button.hovered ? 1.06 : 1
                Behavior on ink { ColorAnimation { duration: Tokens.fade } }
                Behavior on scale {
                    enabled: !Tokens.reducedMotion
                    NumberAnimation { duration: Tokens.fade; easing.type: Easing.OutCubic }
                }
            }
        }
    }
    ColumnLayout {
        id: buttons
        anchors.fill: parent
        anchors.topMargin: 17
        anchors.bottomMargin: 12
        spacing: 7
        SettingsFox { Layout.alignment: Qt.AlignHCenter; Layout.bottomMargin: 10 }
        Repeater {
            id: categories
            model: Nav.categories
            RailButton {
                id: category
                required property var modelData
                required property int index
                objectName: "category-" + index
                text: modelData[0]
                iconPath: modelData[1]
                page: modelData[2][0]
                selected: rail.current === category
            }
        }
        Item { Layout.fillHeight: true }
        RailButton {
            id: account
            objectName: "accountButton"
            text: "Учётная запись"
            iconPath: "account"
            page: Nav.account
            selected: rail.current === account
        }
    }
}
