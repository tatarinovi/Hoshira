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
    onSenderChanged: { pendingRemoval = null; scroll.contentY = 0; }
    onQueryChanged: { pendingRemoval = null; scroll.contentY = 0; }
    onVisibleChanged: if (!visible) {
        resetFilters();
        openGroups = {};
        expanded = {};
        scroll.contentY = 0;
    }
    readonly property var allGroups: {
        if (!visible)
            return [];
        const entries = link.notices.slice();
        const keys = new Set(entries.map(n => n.key));
        for (const [key, live] of Object.entries(notices.live)) {
            if (keys.has(key))
                continue;
            entries.push({key, app: live.notice.appName.slice(0, 80), summary: live.notice.summary.slice(0, 200),
                             body: live.notice.body.slice(0, 900), received_ms: live.received});
        }
        const result = [];
        for (const entry of entries.sort((a,b) => b.received_ms - a.received_ms)) {
            const app = entry.app || Tr.t("common.app");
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
        Icon {
            id: quietButton
            glyph: "quiet"
            enabled: inbox.notices.own && inbox.link.ready && !inbox.notices.scheduled
            selected: inbox.notices.quiet
            text: selected ? Tr.t("notificationCenter.enableBanners") : Tr.t("common.doNotDisturb")
            onClicked: inbox.link.send({v: 1, op: "set", key: "do_not_disturb", value: !selected})
        }
        Icon { glyph: "close"; text: Tr.t("common.close"); onClicked: inbox.closePanel() }
    }
    LabelText {
        visible: inbox.notices.quiet
        color: Tokens.accent
        font.pixelSize: Tokens.label
        text: inbox.notices.scheduled ? Tr.t("notificationCenter.scheduledDnd") : Tr.t("notificationCenter.banners")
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
    Flickable {
        id: scroll
        layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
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
                    readonly property bool confirming: inbox.pendingRemoval?.app === app
                    Layout.fillWidth: true
                    spacing: 5
                    RowLayout {
                        visible: !group.confirming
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
                        ActionButton {
                            visible: group.modelData.entries.length > 1
                            implicitHeight: 26
                            text: group.opened ? Tr.t("common.collapse") : Tr.t("notificationCenter.more") + (group.modelData.entries.length - 1)
                            onClicked: inbox.openGroups = inbox.flipped(inbox.openGroups, group.app)
                        }
                        Icon {
                            visible: group.modelData.entries.length > 1
                            glyph: "trash"
                            implicitWidth: 32
                            implicitHeight: 32
                            Layout.leftMargin: 10
                            text: (inbox.query ? Tr.t("notificationCenter.delete") : Tr.t("notificationCenter.clearGroup")) + " · " + group.app
                            onClicked: inbox.askRemoval(group.app, group.modelData.entries)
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
                                        text: card.modelData.received_ms ? Qt.formatTime(new Date(card.modelData.received_ms), "HH:mm") : ""
                                        color: Tokens.muted
                                        font.family: Tokens.numberFont
                                        font.pixelSize: Tokens.caption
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
            text: inbox.filtering ? Tr.t("common.matchesNo") : Tr.t("notificationCenter.noNotifications")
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
        text: Tr.t("notificationCenter.clearAll")
        onClicked: inbox.notices.clear()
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
