pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../services"

ColumnLayout {
    id: pane
    required property FileShelf shelf
    required property bool receiving
    property string executable: "hoshira"
    property bool previewing: false
    property string selectedUri: ""
    readonly property int selectedIndex: selectedUri ? shelf.entries.findIndex(entry => entry.uri === selectedUri) : -1
    readonly property var selected: shelf.entries[selectedIndex] ?? null
    signal back()
    signal requestFocus()

    Connections {
        target: pane.shelf
        function onEntriesChanged(): void {
            if (pane.selectedUri && !pane.shelf.entries.some(entry => entry.uri === pane.selectedUri)) {
                pane.previewing = false;
                pane.selectedUri = "";
            }
        }
    }
    onReceivingChanged: if (receiving) previewing = false
    onPreviewingChanged: if (!previewing) Qt.callLater(reveal)

    function reveal(): void {
        if (!previewing && selectedIndex >= 0)
            list.positionViewAtIndex(selectedIndex, ListView.Contain);
    }
    function choose(index: int): void {
        if (index < 0 || index >= shelf.entries.length) return;
        selectedUri = shelf.entries[index].uri;
        reveal();
    }
    function handleKey(key: int): bool {
        if (receiving || shelf.sending) return false;
        if (key === Qt.Key_Escape && previewing) {
            previewing = false;
            return true;
        }
        const count = shelf.entries.length;
        if (!count) return false;
        if ([Qt.Key_Right, Qt.Key_Down, Qt.Key_Left, Qt.Key_Up].includes(key)) {
            const next = key === Qt.Key_Right || key === Qt.Key_Down;
            choose(selectedIndex < 0 ? (next ? 0 : count - 1) : selectedIndex + (next ? 1 : -1));
            return true;
        }
        if (key === Qt.Key_Space) {
            if (!selected) choose(0);
            previewing = !previewing;
            return true;
        }
        if ((key === Qt.Key_Return || key === Qt.Key_Enter) && selected) {
            const entry = shelf.localEntry(selected.uri);
            if (entry && !Qt.openUrlExternally(entry.uri))
                shelf.issue = Tr.t("shelfPane.failedOpenFile");
            return true;
        }
        return false;
    }

    spacing: 10

    RowLayout {
        Layout.fillWidth: true
        ActionButton {
            leadingGlyph: "back"
            text: Tr.t("common.back")
            focusPolicy: Qt.NoFocus
            onClicked: {
                if (pane.previewing) pane.previewing = false;
                else pane.back();
            }
        }
        IslandLabel {
            Layout.fillWidth: true
            text: pane.previewing ? (pane.selected?.name ?? "") : Tr.t("shelfPane.shelf") + pane.shelf.entries.length
            wrapMode: Text.NoWrap
            elide: Text.ElideMiddle
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Tokens.body
        }
        ActionButton {
            visible: !pane.previewing && !!pane.shelf.entries.length
            focusPolicy: Qt.NoFocus
            text: Tr.t("common.clear")
            onClicked: pane.shelf.clear()
        }
        ActionButton {
            visible: pane.previewing
            enabled: pane.selectedIndex > 0
            focusPolicy: Qt.NoFocus
            Accessible.name: Tr.t("shelfPane.previousFile")
            Glyph { anchors.centerIn: parent; kind: "back"; size: 16 }
            onClicked: pane.handleKey(Qt.Key_Left)
        }
        ActionButton {
            visible: pane.previewing
            enabled: pane.selectedIndex + 1 < pane.shelf.entries.length
            focusPolicy: Qt.NoFocus
            Accessible.name: Tr.t("shelfPane.nextFile")
            Glyph { anchors.centerIn: parent; kind: "next"; size: 16 }
            onClicked: pane.handleKey(Qt.Key_Right)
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
                text: pane.receiving ? Tr.t("shelfPane.add") : Tr.t("shelfPane.dragFilesFoldersIsland")
                horizontalAlignment: Text.AlignHCenter
            }
        }
        Loader {
            active: pane.previewing && !!pane.selected
            anchors.fill: parent
            anchors.margins: 10
            sourceComponent: ShelfPreview {
                executable: pane.executable
                uri: pane.selected?.uri ?? ""
            }
        }
        ListView {
            id: list
            objectName: "shelfList"
            currentIndex: pane.selectedIndex
            anchors.fill: parent
            anchors.margins: 8
            clip: true
            layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
            boundsBehavior: Flickable.StopAtBounds
            visible: !pane.receiving && !pane.previewing
            spacing: 4
            model: pane.shelf.entries
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 56
                radius: Tokens.radius
                color: drag.active ? Tokens.selected : ListView.isCurrentItem ? Tokens.panelSelection : hover.hovered ? Tokens.hover : Tokens.surface
                border.color: Tokens.accent
                border.width: ListView.isCurrentItem ? 1 : 0
                Item {
                    anchors.fill: parent
                    anchors.rightMargin: 52
                    HoverHandler {
                        id: hover
                        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    }
                    TapHandler {
                        gesturePolicy: TapHandler.DragThreshold
                        onTapped: {
                            pane.choose(row.index);
                            pane.requestFocus();
                        }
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
                    focusPolicy: Qt.NoFocus
                    Accessible.name: Tr.t("shelfPane.remove") + row.modelData.name
                    Glyph { anchors.centerIn: parent; kind: "close"; size: 16 }
                    onClicked: pane.shelf.remove(row.modelData.uri)
                }
            }
        }
    }
    IslandLabel {
        Layout.fillWidth: true
        color: pane.shelf.issue ? Tokens.warning : Tokens.muted
        text: pane.shelf.issue || (pane.previewing ? Tr.t("shelfPane.toggleEnterOpenEscBack")
            : pane.shelf.entries.length ? Tr.t("shelfPane.dragFileAppSelectSpace")
            : Tr.t("shelfPane.shelfUntil"))
    }
}
