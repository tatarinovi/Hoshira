pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
    property var pendingRemoval: null
    function askRemoval(app: string, entries: var): void {
        pendingRemoval = { app, entries: entries.slice() };
    }
    function removeConfirmed(): void {
        const request = pendingRemoval;
        pendingRemoval = null;
        if (request) notices.dismissGroup(request.entries);
    }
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
        scroll.positionViewAtBeginning();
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
        pendingRemoval = null;
        search.clear();
        sender = "";
        senders.positionViewAtBeginning();
    }
    onSenderChanged: { pendingRemoval = null; scroll.positionViewAtBeginning(); }
    onQueryChanged: { pendingRemoval = null; scroll.positionViewAtBeginning(); }
    onVisibleChanged: if (!visible) {
        resetFilters();
        openGroups = {};
        expanded = {};
        snoozeKey = "";
        chooseQuiet = false;
        later = false;
        scroll.positionViewAtBeginning();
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
        const byApp = new Map();
        if (!later) entries.sort((a,b) => b.received_ms - a.received_ms);
        for (const entry of entries) {
            const app = entry.app || Tr.t("common.app");
            let group = byApp.get(app);
            if (!group) {
                group = {app, entries: []};
                byApp.set(app, group);
                result.push(group);
            }
            group.entries.push(entry);
        }
        return result;
    }
    onAllGroupsChanged: {
        if (pendingRemoval && !allGroups.some(g => g.app === pendingRemoval.app)) pendingRemoval = null;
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
            model: [["15m",Tr.t("common.value15Min")], ["1h",Tr.t("aiUsageSettings.oneHour")], ["tomorrow",Tr.t("common.tomorrowMorning")]]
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
            text: Tr.t("common.notifications")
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
            text: inbox.notices.temporary ? Tr.t("common.finish") : Tr.t("notificationCenter.quietFor")
            Accessible.name: inbox.notices.temporary ? Tr.t("notificationCenter.endQuiet") : Tr.t("notificationCenter.startQuiet")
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
            text: inbox.notices.scheduled ? Tr.t("notificationCenter.scheduled")
                : selected ? Tr.t("notificationCenter.disableManual") : Tr.t("common.doNotDisturb")
            onClicked: inbox.link.send({v:1, op:"set", key:"do_not_disturb", value:!inbox.link.quiet})
        }
        Icon { glyph: "close"; text: Tr.t("common.close"); onClicked: inbox.closePanel() }
    }
    LabelText {
        Layout.fillWidth: true
        visible: inbox.notices.quiet || inbox.chooseQuiet
        color: Tokens.accent
        font.pixelSize: Tokens.label
        text: inbox.chooseQuiet ? Tr.t("common.doNotDisturb")
            : inbox.notices.temporary ? Tr.t("common.quietUntilPrefix") + inbox.notices.quietEnd
                + (inbox.notices.scheduled ? Tr.t("notificationCenter.alsoScheduled") : inbox.link.quiet ? Tr.t("notificationCenter.alsoManual") : "")
            : inbox.notices.scheduled ? Tr.t("notificationCenter.scheduledDnd") : Tr.t("notificationCenter.banners")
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
        text: Tr.t("notificationCenter.storageError")
    }
    RowLayout {
        visible: inbox.laterCount > 0
        ActionButton {
            Layout.fillWidth: true
            selected: !inbox.later
            text: Tr.t("notificationCenter.inbox")
            onClicked: inbox.later = false
        }
        ActionButton {
            Layout.fillWidth: true
            selected: inbox.later
            text: Tr.t("notificationCenter.snoozedPrefix") + inbox.laterCount
            onClicked: inbox.later = true
        }
    }
    RowLayout {
        visible: inbox.total > 0 || inbox.filtering
        Field {
            id: search
            Layout.fillWidth: true
            placeholderText: Tr.t("notificationCenter.search")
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
            text: Tr.t("common.resetFilters")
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
            text: modelData || Tr.t("common.all")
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
    // Flatten only expanded groups. ListView creates delegates for the viewport, including
    // when a single sender has thousands of matching messages.
    ListView {
        id: scroll
        layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
        objectName: "notificationList"
        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(0, Math.ceil(contentHeight))
        Layout.minimumHeight: 0
        interactive: contentHeight > height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: scroll.interactive ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }
        reuseItems: true
        spacing: 5
        model: {
            const rows = [];
            for (const group of inbox.groups) {
                const count = inbox.openGroups[group.app] === true ? group.entries.length : 1;
                for (let i = 0; i < count; ++i)
                    rows.push({group, entry:group.entries[i], first:i === 0});
            }
            return rows;
        }
        delegate: ColumnLayout {
            id: group
            required property var modelData
            required property int index
            readonly property var section: modelData.group
            readonly property string app: section.app
            readonly property bool opened: inbox.openGroups[app] === true
            readonly property bool confirming: modelData.first && inbox.pendingRemoval?.app === app
            width: scroll.width - (scroll.interactive ? 9 : 0)
            spacing: 5
            Item { visible: group.index > 0 && group.modelData.first; implicitHeight: 2 }
            RowLayout {
                visible: group.modelData.first && !group.confirming
                Item {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    Image {
                        id: appIcon
                        objectName: "noticeGroupIcon"
                        anchors.fill: parent
                        sourceSize: Qt.size(44, 44)
                        fillMode: Image.PreserveAspectFit
                        readonly property var entry: group.section.entries[0]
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
                ActionButton {
                    visible: group.section.entries.length > 1
                    implicitHeight: 26
                    text: group.opened ? Tr.t("common.collapse") : Tr.t("notificationCenter.more") + (group.section.entries.length - 1)
                    onClicked: inbox.openGroups = inbox.flipped(inbox.openGroups, group.app)
                }
                Icon {
                    visible: group.section.entries.length > 1
                    glyph: "trash"
                    implicitWidth: 32
                    implicitHeight: 32
                    Layout.leftMargin: 10
                    text: (inbox.query ? Tr.t("notificationCenter.delete") : Tr.t("notificationCenter.clearGroup")) + " · " + group.app
                    onClicked: inbox.askRemoval(group.app, group.section.entries)
                }
            }
            RowLayout {
                visible: group.confirming
                LabelText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    maximumLineCount: 3
                    wrapMode: Text.Wrap
                    text: group.confirming ? Tr.t("notificationCenter.deleteGroupQuestion").arg(group.app).arg(inbox.pendingRemoval?.entries.length ?? 0) : ""
                }
                ActionButton {
                    text: Tr.t("common.cancel")
                    onClicked: inbox.pendingRemoval = null
                }
                ActionButton {
                    text: Tr.t("common.delete")
                    onClicked: inbox.removeConfirmed()
                }
            }
            Rectangle {
                id: card
                readonly property var modelData: group.modelData.entry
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
                            text: Tr.t("notificationCenter.snooze")
                            selected: inbox.snoozeKey === card.modelData.key
                            implicitWidth: 26
                            implicitHeight: 26
                            onClicked: inbox.snoozeKey = selected ? "" : card.modelData.key
                        }
                        Icon {
                            glyph: "close"
                            text: Tr.t("notificationCenter.deleteNotification")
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
                            text: Tr.t("notificationCenter.showNow")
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
                            text: modelData.text || Tr.t("common.open")
                            onClicked: inbox.notices.invoke(card.modelData.key,modelData)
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
            text: inbox.filtering ? Tr.t("common.matchesNo") : inbox.laterCount ? Tr.t("notificationCenter.noNew") : Tr.t("notificationCenter.noNotifications")
        }
        LabelText {
            Layout.alignment: Qt.AlignHCenter
            color: Tokens.muted
            font.pixelSize: Tokens.label
            text: inbox.filtering ? Tr.t("notificationCenter.filters") : Tr.t("notificationCenter.messages")
        }
    }
    Item { visible: !inbox.groups.length; Layout.fillHeight: true }
    ActionButton {
        visible: inbox.groups.length > 0 && !inbox.filtering
        Layout.fillWidth: true
        text: inbox.later ? Tr.t("notificationCenter.clearSnoozed") : inbox.laterCount ? Tr.t("notificationCenter.clearInbox") : Tr.t("notificationCenter.clearAll")
        onClicked: {
            if (inbox.laterCount) {
                const entries = [];
                for (const group of inbox.allGroups) {
                    for (const entry of group.entries) entries.push(entry);
                }
                inbox.notices.dismissGroup(entries);
            } else inbox.notices.clear();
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
