pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

Popup {
    id: menu
    required property var options
    signal chosen(var item)
    width: 230 + Math.max(0, Tokens.delta * 8)
    x: Math.max(0, parent.width - 44)
    y: (parent.height - height) / 2
    margins: 8
    padding: 8
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: PopupSurface {}
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Tokens.fade } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Tokens.fade } }
    contentItem: ColumnLayout {
        spacing: 4
        IslandLabel {
            Layout.leftMargin: 8
            Layout.topMargin: 3
            text: Tr.t("yandexChoices.artists")
            font.pixelSize: Tokens.body
            font.weight: Font.DemiBold
        }
        ListView {
            id: list
            clip: true
            Layout.fillWidth: true
            implicitHeight: Math.min(5, count) * (42 + Tokens.delta)
            model: menu.options
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            delegate: AbstractButton {
                id: option
                required property var modelData
                required property int index
                objectName: menu.objectName + "-" + index
                width: list.width
                height: 42 + Tokens.delta
                text: modelData.name
                hoverEnabled: true
                horizontalPadding: 8
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                onClicked: {
                    const value = modelData;
                    menu.close();
                    menu.chosen(value);
                }
                background: HoverFill {
                    radius: Tokens.corner(Tokens.gap)
                    targetColor: option.hovered || option.visualFocus ? Tokens.hover : "transparent"
                }
                contentItem: RowLayout {
                    spacing: 10
                    YandexArtwork {
                        id: portrait
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        round: true
                        picture: option.modelData.artUrl || ""
                        placeholder: ""
                        IslandLabel {
                            anchors.centerIn: parent
                            visible: !portrait.ready
                            color: Tokens.accent
                            font.weight: Font.DemiBold
                            text: Array.from(option.text.trim())[0]?.toUpperCase() || ""
                        }
                    }
                    IslandLabel {
                        Layout.fillWidth: true
                        text: option.text
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
