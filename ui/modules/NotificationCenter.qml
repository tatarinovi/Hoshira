pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: inbox
    required property Notices notices
    signal closePanel
    readonly property CoreLink link: notices.link
    property var openGroups: ({})
    property var expanded: ({})
    property string sender: ""
    property string snoozeKey: ""
    property bool chooseQuiet: false
    property bool later: false
    readonly property int laterCount: link.snoozed.length
    onLaterCountChanged: if (!laterCount) later = false
    Connections {
        target: inbox.link
        function onQuietUntilChanged() { inbox.chooseQuiet = false; }
    }
    onLaterChanged: {
        resetFilters();
        openGroups = {};
        snoozeKey = "";
        scroll.contentY = 0;
    }
    readonly property string query: normalize(search.text)
    readonly property bool filtering: !!sender || !!query
    readonly property int total: allGroups.reduce((count, group) => count + group.entries.length, 0)
    readonly property int count: groups.reduce((count, group) => count + group.entries.length, 0)
    spacing: 9

    function normalize(value: string): string {
        return value.trim().toLowerCase().replace(/ё/g,"е");
    }
    function resetFilters(): void {
        search.clear();
        sender = "";
        senders.positionViewAtBeginning();
    }
    onSenderChanged: scroll.contentY = 0
    onQueryChanged: scroll.contentY = 0
    onVisibleChanged: if (!visible) {
        resetFilters();
        openGroups = {};
        expanded = {};
        snoozeKey = "";
        chooseQuiet = false;
        later = false;
        scroll.contentY = 0;
    }
    readonly property var allGroups: {
        if (!visible)
            return [];
        const entries = later ? link.snoozed.slice() : link.notices.slice();
        const keys = new Set(entries.map(n => n.key));
        for (const [key, live] of later ? [] : Object.entries(notices.live)) {
            if (keys.has(key))
                continue;
            entries.push({key, app: live.notice.appName.slice(0, 80), summary: live.notice.summary.slice(0, 200),
                             body: live.notice.body.slice(0, 900), received_ms: live.received, liveOnly:true});
        }
        const result = [];
        if (!later) entries.sort((a,b) => b.received_ms - a.received_ms);
        for (const entry of entries) {
            const app = entry.app || "Приложение";
            let group = result.find(g => g.app === app);
            if (!group) {
                group = {app, entries: []};
                result.push(group);
            }
            group.entries.push(entry);
        }
        return result;
    }
    onAllGroupsChanged: {
        if (sender && !allGroups.some(g => g.app === sender))
            sender = "";
    }
    readonly property var groups: {
        if (!filtering) return allGroups;
        const terms = query.split(/\s+/);
        const matches = [];
        for (const group of allGroups) {
            if (sender && sender !== group.app) continue;
            const entries = group.entries.filter(item => {
                const text = normalize(group.app + " " + item.summary + " " + item.body);
                return terms.every(word => text.includes(word));
            });
            if (entries.length) matches.push({app:group.app, entries});
        }
        return matches;
    }
    component Durations: RowLayout {
        id: durations
        signal picked(string delay)
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: [["15m","15 мин"], ["1h","1 час"], ["tomorrow","Завтра в 09:00"]]
            ActionButton {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 30
                text: modelData[1]
                onClicked: durations.picked(modelData[0])
            }
        }
    }
    component LabelText: Text {
        color: Tokens.text
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component Icon: ActionButton {
        id: button
        required property string glyph
        implicitWidth: 34
        implicitHeight: 34
        Hint { showing: button.hovered; text: button.text }
        contentItem: Item {
            Glyph { anchors.centerIn: parent; kind: button.glyph; muted: false; scale: 0.88 }
        }
    }
    RowLayout {
        LabelText {
            Layout.fillWidth: true
            font.family: Tokens.headingFont
            font.pixelSize: Tokens.title
            font.weight: Font.DemiBold
            text: "Уведомления"
        }
        LabelText {
            font.family: Tokens.numberFont
            color: Tokens.accent
            text: inbox.filtering ? inbox.count + " / " + inbox.total : String(inbox.total)
        }
        ActionButton {
            id: timedQuiet
            visible: inbox.notices.own
            enabled: inbox.link.ready && !inbox.link.needsUpdate
            leadingGlyph: "clock"
            selected: inbox.chooseQuiet || inbox.notices.temporary
            text: inbox.notices.temporary ? "Завершить" : "Тишина на…"
            Accessible.name: inbox.notices.temporary ? "Завершить временную тишину" : "Включить тишину на время"
            Hint { showing: timedQuiet.hovered; text: timedQuiet.Accessible.name }
            onClicked: {
                if (inbox.notices.temporary) inbox.link.temporaryQuiet("off");
                else inbox.chooseQuiet = !inbox.chooseQuiet;
            }
        }
        Icon {
            id: quietButton
            glyph: "quiet"
            enabled: inbox.notices.own && inbox.link.ready && !inbox.notices.scheduled
            selected: inbox.link.quiet || inbox.notices.scheduled
            text: inbox.notices.scheduled ? "Тишина по расписанию"
                : selected ? "Выключить ручной режим тишины" : "Не беспокоить"
            onClicked: inbox.link.send({v:1, op:"set", key:"do_not_disturb", value:!inbox.link.quiet})
        }
        Icon { glyph: "close"; text: "Закрыть"; onClicked: inbox.closePanel() }
    }
    LabelText {
        Layout.fillWidth: true
        visible: inbox.notices.quiet || inbox.chooseQuiet
        color: Tokens.accent
        font.pixelSize: Tokens.label
        text: inbox.chooseQuiet ? "Не беспокоить"
            : inbox.notices.temporary ? "Тишина до " + inbox.notices.quietEnd
                + (inbox.notices.scheduled ? " · также по расписанию" : inbox.link.quiet ? " · также вручную" : "")
            : inbox.notices.scheduled ? "Не беспокоить · по расписанию" : "Не беспокоить · баннеры скрыты"
    }
    Durations {
        visible: inbox.chooseQuiet
        onPicked: delay => {
            inbox.chooseQuiet = false;
            inbox.link.temporaryQuiet(delay);
        }
    }
    LabelText {
        Layout.fillWidth: true
        visible: inbox.link.notificationStorageError
        wrapMode: Text.Wrap
        color: Tokens.warning
        font.pixelSize: Tokens.label
        text: "Ошибка истории на диске. Проверьте настройки уведомлений."
    }
    RowLayout {
        visible: inbox.laterCount > 0
        ActionButton {
            Layout.fillWidth: true
            selected: !inbox.later
            text: "Входящие"
            onClicked: inbox.later = false
        }
        ActionButton {
            Layout.fillWidth: true
            selected: inbox.later
            text: "Отложенные · " + inbox.laterCount
            onClicked: inbox.later = true
        }
    }
    RowLayout {
        visible: inbox.total > 0 || inbox.filtering
        Field {
            id: search
            Layout.fillWidth: true
            placeholderText: "Поиск по уведомлениям"
            Accessible.name: placeholderText
            maximumLength: 128
            leftPadding: 36
            Glyph {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                size: 16
                kind: "search"
                ink: Tokens.muted
            }
            Keys.onEscapePressed: event => {
                event.accepted = inbox.filtering;
                if (event.accepted) inbox.resetFilters();
            }
        }
        Icon {
            visible: inbox.filtering || !!search.text
            glyph: "reset"
            text: "Сбросить фильтры"
            onClicked: inbox.resetFilters()
        }
    }
    ListView {
        id: senders
        visible: inbox.allGroups.length > 1 || !!inbox.sender
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        clip: true
        orientation: ListView.Horizontal
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: [""].concat(inbox.allGroups.map(g => g.app))
        delegate: ActionButton {
            id: senderPill
            required property string modelData
            width: Math.min(164, implicitWidth)
            height: 30
            text: modelData || "Все"
            selected: inbox.sender === modelData
            Hint { showing: senderPill.hovered && senderPill.implicitWidth > senderPill.width; text: senderPill.text }
            onClicked: inbox.sender = selected ? "" : modelData
        }
        WheelHandler {
            target: null
            onWheel: event => {
                const delta = event.pixelDelta.y || event.angleDelta.y / 2;
                senders.contentX = Math.max(0, Math.min(senders.contentWidth - senders.width, senders.contentX - delta));
            }
        }
    }
    Flickable {
        id: scroll
        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.preferredHeight: Math.ceil(cards.implicitHeight)
        Layout.minimumHeight: 0
        interactive: contentHeight > height
        clip: true
        contentWidth: width
        contentHeight: cards.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: scroll.interactive ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }
        ColumnLayout {
            id: cards
            width: scroll.width - (scroll.contentHeight > scroll.height ? 9 : 0)
            spacing: 12
            Repeater {
                model: inbox.groups
                ColumnLayout {
                    id: group
                    required property var modelData
                    readonly property string app: modelData.app
                    readonly property bool opened: inbox.openGroups[app] === true
                    Layout.fillWidth: true
                    spacing: 5
                    RowLayout {
                        Item {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            Image {
                                id: appIcon
                                objectName: "noticeGroupIcon"
                                anchors.fill: parent
                                sourceSize: Qt.size(44, 44)
                                fillMode: Image.PreserveAspectFit
                                readonly property var entry: group.modelData.entries[0]
                                readonly property var live: inbox.notices.live[entry.key]?.notice
                                source: {
                                    const icon = live?.appIcon || entry.icon || "";
                                    if (icon.startsWith("/")) return "file://" + icon;
                                    if (icon.startsWith("file://") || icon.startsWith("image://")) return icon;
                                    const path = icon ? Quickshell.iconPath(icon, true) : "";
                                    if (path) return path;
                                    const id = live?.desktopEntry || group.app;
                                    const fallback = DesktopEntries.applications.values.length
                                        ? DesktopEntries.heuristicLookup(id)?.icon : "";
                                    return fallback ? Quickshell.iconPath(fallback, true) : "";
                                }
                            }
                            Glyph {
                                anchors.centerIn: parent
                                visible: appIcon.status !== Image.Ready
                                kind: "bell"
                                ink: Tokens.accent
                            }
                        }
                        LabelText {
                            text: group.app
                            Layout.fillWidth: true
                            color: Tokens.accent
                            font.weight: Font.DemiBold
                            font.pixelSize: Tokens.label
                        }
                        Icon {
                            visible: group.modelData.entries.length > 1
                            glyph: "trash"
                            implicitWidth: 26
                            implicitHeight: 26
                            text: (inbox.query ? "Удалить найденные" : "Очистить группу") + " · " + group.app
                            onClicked: inbox.notices.dismissGroup(group.modelData.entries)
                        }
                        ActionButton {
                            visible: group.modelData.entries.length > 1
                            implicitHeight: 26
                            text: group.opened ? "Свернуть" : "Ещё " + (group.modelData.entries.length - 1)
                            onClicked: inbox.openGroups = inbox.flipped(inbox.openGroups, group.app)
                        }
                    }
                    Repeater {
                        model: group.opened ? group.modelData.entries : group.modelData.entries.slice(0,1)
                        Rectangle {
                            id: card
                            required property var modelData
                            readonly property var live: inbox.notices.live[modelData.key]?.notice
                            readonly property bool full: !!inbox.expanded[modelData.key]
                            Layout.fillWidth: true
                            implicitHeight: content.implicitHeight + 20
                            radius: Tokens.radius
                            color: Tokens.surface
                            ColumnLayout {
                                id: content
                                width: card.width - 24
                                x: 12
                                y: 10
                                spacing: 4
                                RowLayout {
                                    LabelText {
                                        Layout.fillWidth: true
                                        text: card.modelData.summary || group.app
                                        font.family: Tokens.headingFont
                                        font.weight: Font.DemiBold
                                        wrapMode: Text.Wrap
                                        maximumLineCount: card.full ? 40 : 1
                                        TapHandler { onTapped: inbox.toggle(card.modelData.key) }
                                    }
                                    LabelText {
                                        visible: !inbox.later
                                        text: card.modelData.received_ms ? Qt.formatTime(new Date(card.modelData.received_ms), "HH:mm") : ""
                                        color: Tokens.muted
                                        font.family: Tokens.numberFont
                                        font.pixelSize: Tokens.caption
                                    }
                                    Icon {
                                        visible: !card.modelData.liveOnly && !inbox.later
                                        enabled: inbox.link.ready && !inbox.link.needsUpdate
                                        glyph: "clock"
                                        text: "Отложить уведомление"
                                        selected: inbox.snoozeKey === card.modelData.key
                                        implicitWidth: 26
                                        implicitHeight: 26
                                        onClicked: inbox.snoozeKey = selected ? "" : card.modelData.key
                                    }
                                    Icon {
                                        glyph: "close"
                                        text: "Удалить уведомление"
                                        implicitWidth: 26
                                        implicitHeight: 26
                                        onClicked: inbox.notices.dismiss(card.modelData.key)
                                    }
                                }
                                LabelText {
                                    Layout.fillWidth: true
                                    visible: !!text
                                    text: card.modelData.body
                                    color: Tokens.muted
                                    wrapMode: Text.Wrap
                                    maximumLineCount: card.full ? 1000 : 2
                                    TapHandler { onTapped: inbox.toggle(card.modelData.key) }
                                }
                                Durations {
                                    visible: inbox.snoozeKey === card.modelData.key && !inbox.later
                                    Layout.topMargin: 4
                                    onPicked: delay => {
                                        inbox.snoozeKey = "";
                                        inbox.notices.snooze(card.modelData.key, delay);
                                    }
                                }
                                RowLayout {
                                    visible: !!card.modelData.remind_ms
                                    Layout.topMargin: 4
                                    LabelText {
                                        Layout.fillWidth: true
                                        color: Tokens.accent
                                        font.pixelSize: Tokens.label
                                        text: card.modelData.remind_ms
                                            ? Qt.formatDateTime(new Date(card.modelData.remind_ms), "dd.MM · HH:mm") : ""
                                    }
                                    ActionButton {
                                        enabled: inbox.link.ready && !inbox.link.needsUpdate
                                        text: "Вернуть сейчас"
                                        implicitHeight: 30
                                        onClicked: inbox.notices.snooze(card.modelData.key, "off")
                                    }
                                }
                                Repeater {
                                    model: card.live?.actions ?? []
                                    ActionButton {
                                        required property var modelData
                                        Layout.topMargin: 5
                                        Layout.fillWidth: true
                                        text: modelData.text || "Открыть"
                                        onClicked: inbox.notices.invoke(card.modelData.key,modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    ColumnLayout {
        visible: !inbox.groups.length
        Layout.alignment: Qt.AlignHCenter
        spacing: 16
        Glyph { Layout.alignment: Qt.AlignHCenter; kind: "bell"; muted: false; scale: 1.4 }
        LabelText {
            Layout.alignment: Qt.AlignHCenter
            text: inbox.filtering ? "Совпадений нет" : inbox.laterCount ? "Нет новых уведомлений" : "Нет уведомлений"
        }
        LabelText {
            Layout.alignment: Qt.AlignHCenter
            color: Tokens.muted
            font.pixelSize: Tokens.label
            text: inbox.filtering ? "Измените запрос или сбросьте фильтры" : "Здесь появятся новые сообщения"
        }
    }
    Item { visible: !inbox.groups.length; Layout.fillHeight: true }
    ActionButton {
        visible: inbox.groups.length > 0 && !inbox.filtering
        Layout.fillWidth: true
        text: inbox.later ? "Удалить отложенные" : inbox.laterCount ? "Очистить входящие" : "Очистить все"
        onClicked: {
            if (inbox.laterCount)
                inbox.notices.dismissGroup(inbox.allGroups.reduce((all, group) => all.concat(group.entries), []));
            else inbox.notices.clear();
        }
    }
    function flipped(source: var, key: string): var {
        const copy = Object.assign({}, source);
        copy[key] = source[key] !== true;
        return copy;
    }
    function toggle(key: string): void {
        expanded = flipped(expanded, key);
    }
}
