pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../services"

ColumnLayout {
    id: pane
    required property FileShelf shelf
    required property bool receiving
    signal back()
    spacing: 10

    RowLayout {
        Layout.fillWidth: true
        ActionButton {
            leadingGlyph: "back"
            text: "Назад"
            onClicked: pane.back()
        }
        IslandLabel {
            Layout.fillWidth: true
            text: "Полка · " + pane.shelf.entries.length
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Tokens.body
        }
        ActionButton {
            visible: !!pane.shelf.entries.length
            text: "Очистить"
            onClicked: pane.shelf.clear()
        }
    }
    IslandCard {
        Layout.fillHeight: true
        Layout.fillWidth: true
        border.width: pane.receiving ? 2 : 0
        border.color: Tokens.accent
        color: pane.receiving ? Tokens.panelSelection : Qt.alpha(Tokens.hover, 0.35)
        Behavior on color { ColorAnimation { duration: Tokens.fade } }
        Column {
            anchors.centerIn: parent
            visible: !pane.shelf.entries.length || pane.receiving
            spacing: 10
            width: parent.width - 32
            Glyph {
                anchors.horizontalCenter: parent.horizontalCenter
                kind: "folder"
                size: 44
                ink: Tokens.accent
            }
            IslandLabel {
                width: parent.width
                text: pane.receiving ? "Отпустите, чтобы добавить на полку" : "Перетащите файлы или папки на остров"
                horizontalAlignment: Text.AlignHCenter
            }
        }
        ListView {
            anchors.fill: parent
            anchors.margins: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            visible: !pane.receiving
            spacing: 4
            model: pane.shelf.entries
            delegate: Rectangle {
                id: row
                required property var modelData
                width: ListView.view.width
                height: 56
                radius: Tokens.radius
                color: drag.active ? Tokens.selected : hover.hovered ? Tokens.hover : Tokens.surface
                Item {
                    anchors.fill: parent
                    anchors.rightMargin: 52
                    HoverHandler {
                        id: hover
                        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    }
                    DragHandler {
                        id: drag
                        target: null
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                    }
                    Drag.active: drag.active
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction
                    Drag.proposedAction: Qt.CopyAction
                    Drag.mimeData: ({"text/uri-list": row.modelData.uri + "\r\n"})
                    Drag.onDragStarted: pane.shelf.sending = true
                    Drag.onDragFinished: pane.shelf.sending = false
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        spacing: 10
                        Glyph {
                            kind: "file"
                            ink: Tokens.accent
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            IslandLabel {
                                Layout.fillWidth: true
                                text: row.modelData.name
                                wrapMode: Text.NoWrap
                                elide: Text.ElideMiddle
                            }
                            IslandLabel {
                                Layout.fillWidth: true
                                text: row.modelData.directory
                                color: Tokens.muted
                                font.pixelSize: 12
                                wrapMode: Text.NoWrap
                                elide: Text.ElideMiddle
                            }
                        }
                    }
                }
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    width: 36
                    Accessible.name: "Убрать с полки " + row.modelData.name
                    Glyph { anchors.centerIn: parent; kind: "close"; size: 16 }
                    onClicked: pane.shelf.remove(row.modelData.uri)
                }
            }
        }
    }
    IslandLabel {
        Layout.fillWidth: true
        color: pane.shelf.issue ? Tokens.warning : Tokens.muted
        text: pane.shelf.issue || (pane.shelf.entries.length ? "Потяните файл в приложение. Очистка полки не удаляет файлы." : "Полка хранит ссылки до перезапуска интерфейса.")
    }
}
