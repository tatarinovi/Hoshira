pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "../services"
import "../modules/naomi"

Window {
    id: window
    required property NaomiChat chat
    title: Tr.t("naomiHistory.naomiHoshira")
    width: Math.min(820, Math.round(Screen.width * 0.7))
    height: Math.min(880, Math.round(Screen.height * 0.78))
    minimumWidth: 440
    minimumHeight: 340
    color: Tokens.panel
    visible: chat.full && !chat.masked
    property bool sentWhileFiltered: false
    function dateLabel(iso: string): string {
        return iso ? iso.split("-").reverse().join(".") : Tr.t("naomiHistory.allDates");
    }
    function showDialog(): void {
        delay.stop();
        search.clear();
        chat.query = chat.date = "";
        sentWhileFiltered = false;
        feed.follow = true;
        chat.page(false);
        composer.focusEditor();
    }
    onClosing: event => { event.accepted = false; chat.close(); }
    onVisibleChanged: {
        if (visible) {
            sentWhileFiltered = false;
            search.clear();
            feed.follow = true;
            Qt.callLater(composer.focusEditor);
        } else delay.stop();
    }
    Shortcut { sequence: "Ctrl+W"; onActivated: window.chat.close() }
    Shortcut { sequence: "Ctrl+F"; onActivated: search.forceActiveFocus() }
    Connections {
        target: window.chat
        function onSentWhileFiltered() { window.sentWhileFiltered = true; }
        function onCleared() { window.sentWhileFiltered = false; search.clear(); }
        function onOpened() {
            if (window.chat.full) { window.raise(); window.requestActivate(); }
        }
        function onPageReady(older) {
            if (!older && feed.follow) Qt.callLater(feed.scrollToBottom);
        }
        function onChanged() { if (feed.follow) Qt.callLater(feed.scrollToBottom); }
    }
    Timer {
        id: delay
        interval: 230
        onTriggered: {
            feed.follow = true;
            window.chat.query = search.text.trim();
            if (!window.chat.query && !window.chat.date) window.sentWhileFiltered = false;
            window.chat.page(false);
        }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.gap * 2
        spacing: Tokens.gap
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: Tr.t("common.allHistory")
                color: Tokens.text; font.family: Tokens.headingFont
                font.weight: Font.DemiBold; font.pixelSize: Tokens.title
            }
            Item { Layout.fillWidth: true }
            ActionButton { text: Tr.t("common.settings"); leadingGlyph: "settings"; onClicked: window.chat.settings(false) }
            ActionButton { text: Tr.t("common.close"); leadingGlyph: "close"; onClicked: window.chat.close() }
        }
        RowLayout {
            Field {
                id: search
                Accessible.name: Tr.t("naomiHistory.search")
                placeholderText: Tr.t("naomiHistory.search")
                Layout.fillWidth: true
                Layout.minimumWidth: 80
                onTextEdited: delay.restart()
                Keys.onEscapePressed: { clear(); delay.restart(); }
            }
            ActionButton {
                id: dates
                text: window.dateLabel(window.chat.date)
                leadingGlyph: "clock"
                trailingGlyph: "down"
                onClicked: picker.open()
                Popup {
                    id: picker
                    y: dates.height + 4
                    x: dates.width - width
                    width: 158
                    height: Math.min(260, days.contentHeight + 14)
                    padding: 7
                    background: PopupSurface {}
                    contentItem: ListView {
                        id: days
                        model: [""].concat(window.chat.dates)
                        clip: true
                        delegate: ActionButton {
                            required property string modelData
                            width: days.width
                            text: window.dateLabel(modelData)
                            selected: window.chat.date === modelData
                            onClicked: {
                                window.chat.date = modelData;
                                delay.restart();
                                picker.close();
                            }
                        }
                    }
                }
            }
        }
        ListView {
            id: feed
            objectName: "naomi-feed"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: Tokens.gap
            boundsBehavior: Flickable.StopAtBounds
            model: window.chat.messages
            property bool follow: true
            function scrollToBottom(): void { if (follow) positionViewAtEnd(); }
            onMovementEnded: follow = atYEnd
            onContentYChanged: if (moving || bar.pressed) follow = atYEnd
            onContentHeightChanged: if (follow) Qt.callLater(scrollToBottom)
            ScrollBar.vertical: ScrollBar { id: bar }
            header: Item {
                width: feed.width
                height: window.chat.more ? earlier.height + Tokens.gap : 0
                visible: window.chat.more
                ActionButton {
                    id: earlier
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Tr.t("naomiHistory.earlier")
                    enabled: !window.chat.paging
                    onClicked: { feed.follow = false; window.chat.page(true); }
                }
            }
            delegate: Column {
                id: entry
                readonly property var record: index >= 0 ? window.chat.messages.get(index) ?? ({}) : ({})
                required property int index
                readonly property string day: Qt.formatDate(new Date(record.time ?? 0), "dd.MM.yyyy")
                width: feed.width - 14
                spacing: Tokens.gap
                Text {
                    visible: entry.index === 0 || (entry.index > 0 &&
                        Qt.formatDate(new Date(window.chat.messages.get(entry.index - 1)?.time ?? 0), "dd.MM.yyyy") !== entry.day)
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: entry.day
                    color: Tokens.muted
                    font.family: Tokens.numberFont; font.pixelSize: Tokens.caption
                }
                ChatBubble {
                    row: entry.record
                    objectName: "naomi-message-" + entry.index
                    chat: window.chat
                    span: entry.width * 0.86
                    x: mine ? entry.width - width : 0
                }
            }
            Text {
                anchors.centerIn: parent
                visible: !feed.count && window.chat.loaded && !window.chat.paging
                text: window.chat.query || window.chat.date ? Tr.t("common.nothingFound") : Tr.t("naomiHistory.noMessages")
                color: Tokens.muted; font.family: Tokens.uiFont; font.pixelSize: Tokens.body
            }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: window.sentWhileFiltered
            Text {
                Layout.fillWidth: true
                text: Tr.t("naomiHistory.messageSent")
                color: Tokens.muted
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.body
                wrapMode: Text.Wrap
            }
            ActionButton {
                objectName: "naomiReturnToDialog"
                text: Tr.t("naomiHistory.backToChat")
                onClicked: window.showDialog()
            }
        }
        ChatComposer { id: composer; Layout.fillWidth: true; chat: window.chat }
    }
}
