pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "../design"
import "Navigation.js" as Nav

Rectangle {
    id: rail
    required property int section
    property bool umbriel: false
    required property int compactWidth
    readonly property int fullWidth: (compactWidth < 60 ? 192 : 216) + Math.max(0, Tokens.delta) * 8
    readonly property bool expanded: width > compactWidth
    signal navigate(int index)
    color: Tokens.expressive ? Tokens.surfaceLow : Qt.tint(Tokens.sidebar, Qt.alpha(Tokens.panel, 0.60))
    readonly property Item current: section === Nav.account ? account
        : categories.count ? categories.itemAt(Nav.category(section)) : null
    Rectangle {
        id: indicator
        objectName: "categoryIndicator"
        visible: !!rail.current
        anchors.horizontalCenter: parent.horizontalCenter
        y: buttons.y + (rail.current?.y ?? 0)
        width: rail.current?.width ?? 0
        height: rail.current?.height ?? 44
        radius: Tokens.expressive ? Tokens.corner((rail.current as T.AbstractButton)?.down ? 14 : 22) : Tokens.radius
        color: Tokens.expressive ? Tokens.primaryContainer : Tokens.panel
        Behavior on radius {
            enabled: Tokens.expressive && !Tokens.reducedMotion
            SpringAnimation { spring: 6; damping: 0.5; epsilon: 0.1 }
        }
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
        implicitHeight: 44
        implicitWidth: rail.width - (rail.compactWidth - 44)
        hoverEnabled: true
        HoverHandler {cursorShape: Qt.PointingHandCursor}
        focusPolicy: Qt.StrongFocus
        Accessible.name: text
        Accessible.selected: selected
        onClicked: rail.navigate(page)
        Hint { showing: !rail.expanded && (button.hovered || button.visualFocus); text: button.text }
        background: HoverFill {
            radius: Tokens.expressive ? Tokens.corner(button.down ? 14 : 22) : Tokens.radius
            targetColor: !button.selected && button.hovered
                ? (Tokens.expressive ? Tokens.surfaceHighest : Tokens.hover) : "transparent"
            border.width: button.visualFocus ? (Tokens.expressive ? 2 : 1) : 0
            border.color: Tokens.focusRing
        }
        contentItem: Item {
            clip: true
            PageText {
                anchors.left: parent.left
                anchors.leftMargin: 44
                anchors.verticalCenter: parent.verticalCenter
                width: rail.fullWidth - rail.compactWidth - 6
                visible: rail.expanded
                text: button.text
                color: button.selected ? (Tokens.expressive ? Tokens.primaryContainerInk : Tokens.fgAccent) : Tokens.text
                typeStyle: button.selected ? MaterialType.labelLargeEmphasized : MaterialType.labelLarge
                font.weight: Tokens.expressive ? typeStyle.weight : button.selected ? Font.DemiBold : Font.Medium
                font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : Tokens.body
                elide: Text.ElideRight
            }
            Glyph {
                x: Math.round((44-width)/2)
                anchors.verticalCenter: parent.verticalCenter
                kind: button.iconPath
                size: Tokens.expressive ? 22 : 20
                ink: Tokens.expressive && button.selected ? Tokens.primaryContainerInk
                    : button.selected || button.hovered ? Tokens.fgAccent : Tokens.text
                scale: Tokens.reducedMotion ? 1 : button.down ? 0.96 : 1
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
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: 4
        Item {
            Layout.fillWidth: true
            Layout.bottomMargin: 8
            implicitHeight: 36
            clip: true
            HoshiraMark {
                objectName: "settingsLogo"
                background: rail.color
                x: Math.round((rail.compactWidth-width)/2)
                anchors.verticalCenter: parent.verticalCenter
            }
            PageText {
                anchors.verticalCenter: parent.verticalCenter
                x: rail.compactWidth - 4
                text: Tr.t("display.hoshira")
                color: Tokens.text
                visible: rail.expanded
                heading: true
                typeStyle: MaterialType.titleLargeEmphasized
                font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : Tokens.title
            }
        }
        Repeater {
            id: categories
            model: Nav.categories
            RailButton {
                id: category
                visible: Nav.entries(index, true, rail.umbriel).length > 0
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
            text: Tr.t("common.account")
            iconPath: "account"
            page: Nav.account
            selected: rail.current === account
        }
    }
}
