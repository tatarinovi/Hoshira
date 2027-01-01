pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import "../design"
import "../services"

Item {
    id: strip
    required property string outputName
    required property TrayService service
    required property bool atTop
    property Image wallpaper: null
    property var currentMenu: null
    property bool expanded: false
    readonly property bool collapsible: !Tokens.prefs.tray_all && service.items.length > service.active.length
    readonly property var entries: expanded || Tokens.prefs.tray_all ? service.items : service.active
    implicitWidth: (entries.length + (collapsible ? 1 : 0)) * Tokens.itemHeight
    AbstractButton {
        id: reveal
        visible: strip.collapsible
        width: visible ? Tokens.itemHeight : 0
        height: Tokens.itemHeight
        anchors.verticalCenter: parent.verticalCenter
        Accessible.name: strip.expanded ? Tr.t("trayStrip.hideIcons") : Tr.t("trayStrip.showIcons")
        onClicked: strip.expanded = !strip.expanded
        contentItem: Item {
            Glyph {
                anchors.centerIn: parent
                kind: "back"
                ink: reveal.hovered ? Tokens.accent : Tokens.muted
                rotation: strip.expanded ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: Tokens.fade; easing.type: Easing.OutCubic } }
            }
        }
    }
    ListView {
        id: icons
        anchors.left: reveal.right
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: Tokens.itemHeight
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: strip.entries
        ScrollBar.horizontal: ScrollBar {
            height: 4
            policy: icons.contentWidth > icons.width ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        }
        delegate: HoverFill {
            id: tile
            required property var modelData
            readonly property string label: modelData.tooltipTitle || modelData.title || modelData.id
            width: Tokens.itemHeight
            height: width
            radius: Tokens.corner(Tokens.gap)
            targetColor: pointer.containsMouse ? Tokens.hover : "transparent"
            Accessible.name: label
            function dispatch(button: int): void {
                strip.service.press(modelData, button, menu);
            }
            TrayMenu {
                id: menu
                wallpaper: strip.wallpaper
                panelExtent: strip.height
                atTop: strip.atTop
                handle: tile.modelData.menu
                onAboutToShow: strip.currentMenu = menu
                onClosed: if (strip.currentMenu === menu)
                    strip.currentMenu = null
            }
            Image {
                id: icon
                anchors.centerIn: parent
                width: 20
                height: 20
                sourceSize: Qt.size(20, 20)
                source: tile.modelData.icon
                fillMode: Image.PreserveAspectFit
            }
            Text {
                font.family: Tokens.uiFont
                anchors.centerIn: parent
                visible: icon.status !== Image.Ready
                text: tile.label.slice(0, 1).toUpperCase() || "?"
                color: Tokens.text
            }
            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                width: 6
                height: 6
                radius: 3
                color: Tokens.warning
                visible: strip.service.attention(tile.modelData)
            }
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: event => tile.dispatch(event.button)
                onWheel: event => strip.service.scroll(tile.modelData, event.angleDelta)
                Hint { showing: pointer.containsMouse && !pointer.pressed; text: tile.label }
            }
        }
    }
}
