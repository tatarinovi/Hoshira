pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import "../design"
import "../services"

Item {
    id: button
    required property StatusService service
    required property int currentPage
    required property var row
    signal navigate(int page)
    signal stopRecording()
    implicitWidth: cell.width
    implicitHeight: Tokens.itemHeight
    component CaptureDot: Rectangle {
        width: 7
        height: width
        radius: width / 2
        color: Tokens.recording
        anchors.right: parent.right
        anchors.top: parent.top
    }
    MouseArea {
        id: cell
        anchors.centerIn: parent
        readonly property var modelData: button.row
        readonly property string icon: modelData?.icon ?? ""
        readonly property int page: {
            switch (icon) {
            case "wifi": case "wired": case "offline": return 1;
            case "charge": case "battery": return 2;
            case "bluetooth": return 3;
            case "sound": return 4;
            default: return -1;
            }
        }
        readonly property string description: icon === "mic"
            ? Tr.t("statusButton.microphone") + button.service.media.microphoneUsers.join(", ")
            : [modelData?.title, modelData?.value].filter(Boolean).join(" · ")
        objectName: icon === "sound" ? "panelSpeaker" : ""
        width: Tokens.expressive ? Math.max(Tokens.itemHeight, content.implicitWidth + 8) : content.implicitWidth + 4
        height: Tokens.itemHeight
        acceptedButtons: page >= 0 || icon === "bell" || modelData?.localRecording ? Qt.LeftButton : Qt.NoButton
        hoverEnabled: true
        readonly property bool interactive: acceptedButtons !== Qt.NoButton
        readonly property bool selected: page >= 0 && button.currentPage === page
        cursorShape: Tokens.expressive && interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        activeFocusOnTab: Tokens.expressive && interactive
        Keys.onReturnPressed: event => { event.accepted = activeFocusOnTab; if (event.accepted) click(); }
        Keys.onSpacePressed: event => { event.accepted = activeFocusOnTab; if (event.accepted) click(); }
        Accessible.role: acceptedButtons === Qt.NoButton ? Accessible.StaticText : Accessible.Button
        Accessible.name: description
        Accessible.onPressAction: click()
        function click(): void {
            if (modelData?.localRecording)
                button.stopRecording();
            else if (icon === "bell")
                button.navigate(-1);
            else if (page >= 0)
                button.navigate(page);
        }
        onClicked: click()
        onWheel: event => {
            event.accepted = icon === "sound" && button.service.media.available;
            if (event.accepted)
                button.service.media.scrollVolume(event.angleDelta.y);
        }
        Hint { showing: cell.containsMouse && (button.currentPage < 0 || cell.page < 0); text: cell.description }
        HoverFill {
            anchors.fill: parent
            radius: Tokens.corner(height / 2)
            border.width: Tokens.expressive && cell.activeFocus ? 2 : 0
            border.color: Tokens.focusRing
            targetColor: Tokens.expressive && cell.interactive
                ? Qt.tint(cell.selected ? Tokens.primaryContainer : "transparent",
                    Qt.alpha(cell.selected ? Tokens.primaryContainerInk : Tokens.text, cell.pressed || cell.activeFocus ? .10 : cell.containsMouse ? .08 : 0))
                : cell.acceptedButtons !== Qt.NoButton && (cell.containsMouse || (cell.page >= 0 && button.currentPage === cell.page)) ? Tokens.hover : "transparent"
        }
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 3
            Glyph {
                kind: cell.modelData?.localRecording ? "record" : cell.icon
                CaptureDot { visible: cell.icon === "monitor" }
                muted: cell.modelData?.muted ?? false
            }
            Text {
                font.family: Tokens.numberFont
                visible: text !== ""
                text: cell.modelData?.shortText ?? ""
                height: Tokens.glyph
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: Tokens.body
                color: Tokens.text
            }
        }
    }
}
