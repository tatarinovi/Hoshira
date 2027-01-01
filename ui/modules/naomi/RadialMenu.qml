pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../../services"
import "../../i18n/Tr.js" as Tr

Item {
    id: ring
    required property NaomiChat chat
    property bool more: false
    property real reveal: 1
    opacity: reveal
    NumberAnimation on reveal {
        running: ring.visible
        from: 0; to: 1
        duration: Tokens.menuReveal
        easing.type: Easing.OutCubic
    }
    implicitWidth: 408 + 9 * Tokens.delta
    implicitHeight: 276 + 6 * Tokens.delta
    onVisibleChanged: if (!visible) more = false

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width * .56, parent.height * .8)
        height: width
        radius: width / 2
        color: Qt.alpha(Tokens.panel, .38)
        border.color: Qt.alpha(Tokens.accent, .75)
    }
    ActionButton {
        id: portrait
        enabled: !ring.more
        anchors.centerIn: parent
        width: Math.min(parent.width * .23, parent.height * .38)
        height: width
        Accessible.name: Tr.t("common.naomi")
        background: Rectangle {
            radius: width / 2
            color: Tokens.panel
            border.color: Tokens.accent
            border.width: portrait.hovered || portrait.visualFocus ? 3 : 1
        }
        contentItem: Image {
            source: "../../assets/naomi/wardrobe/eclipse.png"
            sourceClipRect: Qt.rect(76, 0, 82, 82)
            fillMode: Image.PreserveAspectFit
        }
        onClicked: ring.more = true
    }
    Repeater {
        model: [[Tr.t("naomiMenu.dialog"), "chat", 0, -1],
                [Tr.t("naomiMenu.wardrobe"), "palette", -1, 0],
                [Tr.t("common.settings"), "settings", 1, 0],
                [Tr.t("naomiMenu.hideHour"), "clock", 0, 1]]
        ActionButton {
            id: choice
            enabled: !ring.more
            required property int index
            required property var modelData
            objectName: "naomi-option-" + index
            text: modelData[0]
            width: ring.width * (index === 3 ? .44 : .34)
            height: ring.height * .23
            x: (ring.width - width) * (1 + modelData[2]) / 2
            y: (ring.height - height) * (1 + modelData[3]) / 2
            transform: Translate {
                x: -choice.modelData[2] * 32 * (1 - ring.reveal)
                y: -choice.modelData[3] * 24 * (1 - ring.reveal)
            }
            background: PopupSurface {
                color: choice.hovered || choice.visualFocus || choice.down ? Tokens.panelSelection : Tokens.panel
                border.color: Qt.alpha(Tokens.accent, choice.hovered ? 1 : .5)
            }
            contentItem: Item {
                Column {
                    anchors.centerIn: parent
                    spacing: 3
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; kind: choice.modelData[1]; ink: Tokens.accent; size: 20 }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: choice.text
                        font.family: Tokens.uiFont
                        font.pixelSize: Tokens.label
                        color: Tokens.text
                    }
                }
            }
            onClicked: {
                if (!index) ring.chat.show("quick");
                else if (index === 3) ring.chat.hide(3600);
                else ring.chat.settings(false, index === 1);
            }
        }
    }
    NaomiMenu {
        anchors.centerIn: parent
        chat: ring.chat
        visible: ring.more
        NumberAnimation on opacity {
            running: ring.more
            from: 0; to: 1
            duration: Tokens.menuFade
        }
        width: Math.min(ring.width, implicitWidth)
    }
}
