pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import Quickshell
import "../../design"
import "../../services"

Item {
    id: quick
    required property NaomiChat chat
    required property real available
    readonly property int gap: Tokens.gap
    readonly property real room: Math.max(0, available - header.height - composer.height - 2 * gap)
    SystemClock { id: clock; enabled: quick.visible; precision: SystemClock.Minutes }
    readonly property string currentDay: clock.date.toDateString()
    function today(messages: var, day: string): var {
        return messages.filter(row => new Date(row.time).toDateString() === day).slice(-3);
    }
    readonly property var rows: {
        if (!visible) return [];
        const messages = chat.invitation
            ? chat.latest.concat([chat.invitation]).sort((a,b) => a.time - b.time) : chat.latest;
        return today(messages, currentDay);
    }
    // Сохраняем ход анимации при замене pending на готовый ответ.
    readonly property string newest: rows.map(row => row.id ?? row.time).slice(-1).join("")
    property real arrival: 1
    onNewestChanged: if (newest) appear.restart()
    NumberAnimation {
        id: appear
        target: quick
        property: "arrival"
        from: 0; to: 1
        duration: Tokens.bannerFade
        easing.type: Easing.OutCubic
    }
    height: viewport.height + header.height + composer.height + 2 * gap
    function focusEditor(): void { composer.focusEditor(); }
    Item {
        id: header
        width: parent.width
        height: Tokens.itemHeight
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Tr.t("common.today")
            color: Tokens.text
            font.family: Tokens.headingFont
            font.pixelSize: Tokens.body
            font.weight: Font.DemiBold
            style: Text.Raised
            styleColor: Tokens.panel
        }
        Row {
            anchors.right: parent.right
            spacing: quick.gap
            Repeater {
                model: ["history", "close"]
                ActionButton {
                    id: button
                    required property string modelData
                    width: header.height
                    height: width
                    Accessible.name: modelData === "history" ? Tr.t("common.allHistory") : Tr.t("common.close")
                    background: PopupSurface { radius: Tokens.radius; border.color: button.hovered || button.visualFocus ? Tokens.accent : Tokens.muted }
                    contentItem: Item {
                        Glyph { anchors.centerIn: parent; kind: button.modelData; ink: Tokens.accent; size: 17 }
                    }
                    onClicked: modelData === "history" ? quick.chat.show("history") : quick.chat.close()
                }
            }
        }
    }
    Flickable {
        id: viewport
        objectName: "naomi-bubbles"
        y: header.height + quick.gap
        width: parent.width
        height: Math.min(quick.room, contentHeight)
        contentHeight: column.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        property bool follow: true
        onMovementEnded: follow = atYEnd
        function scrollEnd(): void { if (follow) contentY = Math.max(0, contentHeight - height); }
        onContentHeightChanged: Qt.callLater(scrollEnd)
        onHeightChanged: Qt.callLater(scrollEnd)
        Connections {
            target: quick
            function onNewestChanged() { viewport.follow = true; Qt.callLater(viewport.scrollEnd); }
        }
        Column {
            id: column
            width: parent.width - 12
            spacing: quick.gap
            Repeater {
                model: quick.rows
                ChatBubble {
                    id: bubble
                    required property var modelData
                    chat: quick.chat
                    row: modelData
                    compact: true
                    opacity: String(row.id ?? row.time) === quick.newest ? quick.arrival : 1
                    transform: Translate { y: (1 - bubble.opacity) * 6 }
                    span: column.width
                    x: mine ? column.width - width : 0
                }
            }
        }
    }
    ChatComposer { id: composer; width: parent.width; anchors.bottom: parent.bottom; chat: quick.chat }
}
