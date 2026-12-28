pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

Item {
    id: deck
    objectName: "activityDeck"
    required property LiveActivities live
    required property bool reducedMotion
    property alias weatherCard: forecast.data
    readonly property bool showWeather: live.count === 1 || live.selected === "weather"
    signal activate()
    implicitHeight: 104
    readonly property int layers: Math.min(2, Math.max(0, live.count - 1))
    readonly property bool recording: live.selected === "record"
    readonly property color tint: recording ? Tokens.warning : Tokens.accent
    Repeater {
        model: deck.layers
        Item {
            required property int index
            readonly property int depth: index + 1
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(0, parent.width - depth * 22)
            height: 5
            y: front.height + index * height
            clip: true
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: Tokens.radius * 2
                radius: Tokens.radius
                color: Qt.alpha(Tokens.accent, 0.32 / parent.depth)
            }
        }
    }
    Rectangle {
        id: front
        opacity: deck.live.compact ? 1 : deck.live.reveal
        width: parent.width
        height: parent.height - deck.layers * 5
        radius: Tokens.radius
        color: deck.showWeather ? "transparent" : Tokens.surface
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: deck.showWeather ? "transparent" : Qt.alpha(deck.tint, 0.08)
            Behavior on color { ColorAnimation { duration: deck.reducedMotion ? 0 : Tokens.fade } }
        }
        RowLayout {
            id: content
            visible: !deck.showWeather
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.bottomMargin: deck.layers ? 16 : 0
            spacing: 12
            Glyph {
                objectName: "activityIcon"
                kind: deck.live.icon
                size: 24
                ink: deck.tint
            }
            ColumnLayout {
                objectName: "activityCopy"
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.alignment: Qt.AlignVCenter
                spacing: 4
                IslandLabel {
                    objectName: "activityTitle"
                    Layout.fillWidth: true
                    lineHeight: 1
                    text: deck.live.title
                    font.pixelSize: Tokens.body
                    font.weight: Font.DemiBold
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }
                IslandLabel {
                    Layout.fillWidth: true
                    lineHeight: 1
                    text: deck.live.detail
                    color: Tokens.muted
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }
                UpdateProgress {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 3
                    visible: !!step
                    step: deck.live.step
                    reducedMotion: deck.reducedMotion
                }
            }
            IslandLabel {
                objectName: "activityCounter"
                visible: !!text
                text: deck.live.value
                lineHeight: 1
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.body
                font.weight: Font.DemiBold
                font.features: ({"tnum": 1})
                wrapMode: Text.NoWrap
                color: Tokens.accent
            }
            AbstractButton {
                id: action
                objectName: "activityAction"
                implicitWidth: 34
                implicitHeight: 34
                hoverEnabled: true
                Accessible.name: deck.recording ? "Остановить запись" : "Открыть " + deck.live.title
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                background: Rectangle {
                    radius: Tokens.radius
                    color: Qt.alpha(deck.tint, action.hovered ? 0.24 : 0.12)
                    Rectangle {
                        visible: deck.recording
                        anchors.centerIn: parent
                        width: 12
                        height: width
                        radius: 3
                        color: deck.tint
                    }
                    Glyph {
                        anchors.centerIn: parent
                        visible: !deck.recording
                        kind: "next"
                        ink: deck.tint
                        size: 17
                    }
                }
                property string pressedKey
                onPressed: pressedKey = deck.live.selected
                onClicked: if (pressedKey === deck.live.selected) deck.activate()
            }
        }
        Item {
            id: forecast
            anchors.fill: parent
            visible: deck.showWeather
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            visible: deck.layers > 0
            Repeater {
                model: Math.min(7, deck.live.count)
                AbstractButton {
                    id: dot
                    required property int index
                    readonly property int positionIndex: index + Math.max(0, Math.min(deck.live.index - 3, deck.live.count - 7))
                    width: 19
                    height: 16
                    Accessible.name: "Операция " + (positionIndex + 1)
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onClicked: deck.live.switchTo(deck.live.cards[positionIndex])
                    background: Item {
                        Rectangle {
                            anchors.centerIn: parent
                            width: dot.positionIndex === deck.live.index ? 13 : 5
                            height: 5
                            radius: 3
                            color: dot.positionIndex === deck.live.index ? Tokens.accent : Tokens.muted
                            Behavior on width { NumberAnimation { duration: deck.reducedMotion ? 0 : Tokens.fade } }
                        }
                    }
                }
            }
        }
    }
    // Receive the wheel above buttons and the forecast, without taking clicks.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        enabled: deck.layers > 0
        property real distance: 0
        property int direction: 0
        Timer { id: gesture; interval: 170 }
        onWheel: event => {
            const angle = event.angleDelta.y;
            const pixels = event.pixelDelta.y;
            if (!angle && !pixels) {
                event.accepted = false;
                return;
            }
            event.accepted = true;
            // Wayland can supply both deltas for one wheel detent.
            const delta = Math.abs(angle) >= 120 || !pixels ? angle / 120 : pixels / 36;
            const first = !gesture.running || direction * delta < 0;
            if (first) distance = 0;
            distance += delta;
            if (first || Math.abs(distance) >= 1) {
                deck.live.advance(delta > 0 ? -1 : 1);
                direction = Math.sign(delta);
                distance = 0;
            }
            gesture.restart();
        }
    }
}
