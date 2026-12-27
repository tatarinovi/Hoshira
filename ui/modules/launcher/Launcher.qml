pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../design"

FocusScope {
    id: launcher
    implicitHeight: Tokens.islandHeight + 10 + 54 * Math.max(1, Math.min(6, results.length))
    required property var service
    required property bool atTop
    readonly property var results: service.results
    onResultsChanged: {
        list.currentIndex = results.length ? 0 : -1;
        list.positionViewAtBeginning();
    }
    function move(delta: int): void {
        if (results.length)
            list.currentIndex = (list.currentIndex + delta + results.length) % results.length;
    }
    function accept(): void {
        service.launch(results[list.currentIndex]);
    }
    Item {
        id: field
        height: Tokens.islandHeight
        width: parent.width
        y: launcher.atTop ? 0 : parent.height - height
        Glyph {
            kind: "search"
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            ink: Tokens.accent
            width: 20
            height: 20
        }
        TextField {
            font.family: Tokens.uiFont
            id: query
            x: 48
            width: parent.width - 102 - mode.width
            height: parent.height
            focus: true
            maximumLength: 256
            onTextChanged: launcher.service.query = text
            placeholderText: "Найти приложение"
            placeholderTextColor: Tokens.muted
            color: Tokens.text
            font.pixelSize: 16
            background: null
            Keys.onDownPressed: launcher.move(1)
            Keys.onUpPressed: launcher.move(-1)
            onAccepted: launcher.accept()
        }
        AbstractButton {
            id: mode
            HoverHandler { enabled: mode.enabled; cursorShape: Qt.PointingHandCursor }
            visible: launcher.service.link.ready && parent.width > 320
            width: visible ? 92 : 0
            x: parent.width - width - 46
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            focusPolicy: Qt.NoFocus
            text: launcher.service.recentOnly ? "Все" : "Недавние"
            Accessible.name: text
            onClicked: launcher.service.recentOnly = !launcher.service.recentOnly
            background: Rectangle {
                radius: 14
                color: mode.hovered ? Tokens.hover : Tokens.selected
                Behavior on color { ColorAnimation { duration: Tokens.fade } }
            }
            contentItem: Text {
                font.family: Tokens.uiFont
                text: mode.text
                color: Tokens.accent
                font.pixelSize: Tokens.caption
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
        AbstractButton {
            HoverHandler { enabled: parent.enabled; cursorShape: Qt.PointingHandCursor }
            width: 48
            height: parent.height
            anchors.right: parent.right
            focusPolicy: Qt.NoFocus
            Accessible.name: "Закрыть"
            onClicked: launcher.service.close()
            contentItem: Item {
                Glyph { anchors.centerIn: parent; kind: "close"; ink: Tokens.muted }
            }
        }
    }
    ListView {
        id: list
        x: 10
        width: parent.width - 20
        y: launcher.atTop ? field.height : 10
        height: parent.height - field.height - 10
        clip: true
        model: launcher.results
        populate: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Tokens.fade; easing.type: Easing.OutCubic }
        }
        boundsBehavior: Flickable.StopAtBounds
        Text {
            font.family: Tokens.uiFont
            anchors.centerIn: parent
            color: Tokens.muted
            visible: !list.count && !launcher.service.pending
            text: launcher.service.recentOnly ? "Нет недавних совпадений" : "Приложения не найдены"
        }
        delegate: AbstractButton {
            id: row
            HoverHandler { enabled: row.enabled; cursorShape: Qt.PointingHandCursor }
            required property var modelData
            required property int index
            width: list.width
            height: 54
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: modelData.entry.name
            onClicked: launcher.service.launch(modelData)
            background: Rectangle {
                radius: Tokens.radius
                color: row.ListView.isCurrentItem ? Tokens.selected : row.hovered ? Tokens.hover : "transparent"
                Behavior on color { ColorAnimation { duration: Tokens.fade } }
                Rectangle {
                    width: 2
                    height: 18
                    anchors.verticalCenter: parent.verticalCenter
                    color: Tokens.accent
                    visible: row.ListView.isCurrentItem
                }
            }
            contentItem: Item {
                Image {
                    id: icon
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    sourceSize: Qt.size(28, 28)
                    width: 28
                    height: 28
                    source: row.modelData.icon
                }
                Text {
                    font.family: Tokens.uiFont
                    visible: icon.status !== Image.Ready
                    anchors.centerIn: icon
                    text: row.modelData.entry.name.slice(0, 1)
                    font.pixelSize: 18
                    color: Tokens.accent
                }
                Column {
                    x: 52
                    width: parent.width - 98
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        font.family: Tokens.headingFont
                        font.weight: Font.Medium
                        width: parent.width
                        text: row.modelData.entry.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Tokens.text
                        font.pixelSize: Tokens.body
                    }
                    Text {
                        font.family: Tokens.uiFont
                        width: parent.width
                        text: row.modelData.entry.genericName || row.modelData.entry.comment || row.modelData.entry.id
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Tokens.muted
                        font.pixelSize: Tokens.caption
                    }
                }
                Glyph {
                    kind: "enter"
                    ink: Tokens.accent
                    visible: row.ListView.isCurrentItem
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                }
            }
        }
    }
}
