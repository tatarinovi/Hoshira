pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../../design"
import "../../services"
import "../../i18n/Tr.js" as Tr

Item {
    id: ring
    required property NaomiChat chat
    property bool more: false
    readonly property list<int> durations: [5, 10, 30, 60]
    property int durationIndex: 3
    readonly property int minutes: durations[durationIndex]
    function step(direction: int): void {
        durationIndex = (durationIndex + direction + durations.length) % durations.length;
    }
    readonly property bool opened: chat.view === "menu"
    property real reveal: opened ? 1 : 0
    opacity: reveal
    Behavior on reveal {
        enabled: !Tokens.reducedMotion
        NumberAnimation {
            duration: ring.opened ? Tokens.menuReveal : Tokens.menuFade
            easing.type: ring.opened ? Easing.OutCubic : Easing.InQuad
        }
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
        id: moreButton
        objectName: "naomi-more"
        readonly property bool highlighted: hovered || visualFocus
        enabled: !ring.more
        anchors.centerIn: parent
        width: Math.min(parent.width * .23, parent.height * .38)
        height: width
        text: Tr.t("naomiMenu.more")
        background: Rectangle {
            radius: width / 2
            color: moreButton.highlighted ? Tokens.panelSelection : Tokens.panel
            border.color: Tokens.accent
            border.width: moreButton.highlighted ? 3 : 1
        }
        contentItem: Item {
            Shape {
                objectName: "naomi-star"
                anchors.centerIn: parent
                preferredRendererType: Shape.CurveRenderer
                width: 100
                height: 100
                scale: moreButton.width / width
                rotation: Tokens.reducedMotion ? 0 : (moreButton.highlighted ? 24 : 0) - 32 * (1 - ring.reveal)
                Behavior on rotation {
                    enabled: ring.reveal === 1 && !Tokens.reducedMotion
                    NumberAnimation { duration: Tokens.menuReveal; easing.type: Easing.OutCubic }
                }
                ShapePath {
                    strokeWidth: -1
                    fillColor: Tokens.accent
                    PathSvg { path: "M50 20 Q55 45 78 50 Q55 55 50 80 Q45 55 22 50 Q45 45 50 20 Z" }
                }
                ShapePath {
                    strokeWidth: -1
                    fillColor: Tokens.text
                    PathSvg { path: "M70 21 Q72 29 79 31 Q72 33 70 41 Q68 33 61 31 Q68 29 70 21 Z M31 60 L35 66 L31 72 L27 66 Z" }
                }
            }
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
            readonly property bool timerChoice: index === 3
            text: timerChoice && ring.minutes !== 60 ? Tr.t("naomiMenu.hideMinutes").arg(ring.minutes) : modelData[0]
            width: ring.width * (timerChoice ? .64 : .34)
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
            Repeater {
                model: choice.timerChoice ? 2 : 0
                ActionButton {
                    id: arrow
                    required property int index
                    objectName: index ? "naomi-hide-next" : "naomi-hide-prev"
                    text: index ? Tr.t("naomiMenu.nextDuration") : Tr.t("naomiMenu.prevDuration")
                    width: Math.min(40, choice.width * .18)
                    height: choice.height - 12
                    y: 6
                    x: index ? choice.width - width - 6 : 6
                    background: HoverFill {
                        radius: Tokens.radius
                        targetColor: arrow.hovered || arrow.visualFocus || arrow.down ? Tokens.hover : "transparent"
                    }
                    contentItem: Glyph { kind: arrow.index ? "next" : "back"; ink: Tokens.accent; size: 20 }
                    onClicked: ring.step(index ? 1 : -1)
                }
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                enabled: choice.timerChoice && choice.enabled
                property real remainder: 0
                onVisibleChanged: remainder = 0
                onWheel: event => {
                    remainder += event.angleDelta.y / 120;
                    const steps = Math.trunc(remainder);
                    if (steps) {
                        ring.step(steps % ring.durations.length);
                        remainder -= steps;
                    }
                    event.accepted = true;
                }
            }
            onClicked: {
                if (!index) ring.chat.show("quick");
                else if (timerChoice) ring.chat.hide(ring.minutes * 60);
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
