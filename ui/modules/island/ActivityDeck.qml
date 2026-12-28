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
    property real scroll: 0
    WheelHandler {
        enabled: deck.visible && deck.layers > 0
        onWheel: event => {
            event.accepted = true;
            const delta = event.pixelDelta.y ? event.pixelDelta.y / 48 : event.angleDelta.y / 120;
            if (delta * deck.scroll < 0) deck.scroll = 0;
            deck.scroll += delta;
            resetScroll.restart();
            if (Math.abs(deck.scroll) >= 1) {
                const direction = deck.scroll > 0 ? -1 : 1;
                deck.scroll = 0;
                deck.live.advance(direction);
            }
        }
    }
    Timer { id: resetScroll; interval: 180; onTriggered: deck.scroll = 0 }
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
            transform: Translate { id: shift }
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
                    onClicked: deck.live.selected = deck.live.cards[positionIndex]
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
    Connections {
        target: deck.live
        function onSelectedChanged() {
            if (!deck.visible || deck.reducedMotion) return;
            slide.from = deck.live.index > slide.lastIndex ? 10 : -10;
            slide.lastIndex = deck.live.index;
            slide.restart();
        }
    }
    NumberAnimation {
        id: slide
        property int lastIndex: 0
        target: shift
        property: "x"
        to: 0
        duration: Tokens.fade
        easing.type: Easing.OutCubic
    }
}
