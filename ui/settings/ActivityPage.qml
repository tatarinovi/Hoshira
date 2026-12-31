pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    property int period: 1
    property var days: []
    property string issue: ""
    property bool clearing: false
    property bool confirming: false
    property bool loaded: false
    property int limit: 8
    readonly property var report: summarize(days, period)
    readonly property bool busy: task.running
    spacing: 16

    function duration(seconds: int): string {
        if (seconds < 60) return seconds + Tr.t("common.seconds");
        const hours = Math.floor(seconds / 3600);
        const minutes = Math.floor(seconds / 60) % 60;
        return hours ? hours + Tr.t("common.hours") + (minutes ? " " + minutes + Tr.t("common.minutes") : "") : minutes + Tr.t("common.minutes");
    }
    function summarize(records: var, count: int): var {
        const totals = new Map();
        const bars = [];
        const date = new Date();
        date.setHours(12,0,0,0);
        date.setDate(date.getDate() - count + 1);
        let total = 0, peak = 1;
        for (let i = 0; i < count; ++i) {
            const key = Qt.formatDate(date,"yyyy-MM-dd");
            const apps = records.find(day => day.date === key)?.apps ?? {};
            let seconds = 0;
            for (const app of Object.keys(apps)) {
                if (!Number.isFinite(apps[app]) || apps[app] <= 0) continue;
                totals.set(app, (totals.get(app) ?? 0) + apps[app]);
                seconds += apps[app];
            }
            total += seconds;
            peak = Math.max(peak,seconds);
            bars.push({day:date.getDate(), date:Qt.formatDate(date,"dd.MM"), seconds:seconds});
            date.setDate(date.getDate() + 1);
        }
        const rows = [];
        totals.forEach((seconds,app) => rows.push({app:app, seconds:seconds}));
        rows.sort((a,b) => b.seconds - a.seconds || a.app.localeCompare(b.app));
        return {total:total, peak:peak, bars:bars, rows:rows};
    }
    function request(clear: bool): void {
        if (busy || !link.executable) return;
        issue = "";
        clearing = clear;
        confirming = false;
        task.command = [link.executable,"--json","activity",clear ? "clear" : "get"];
        task.running = true;
    }
    Component.onCompleted: request(false)
    Timer {
        running: page.visible && page.link.activityTracking && !page.confirming
        interval: 60000
        repeat: true
        onTriggered: page.request(false)
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => {
            try {
                const data = JSON.parse(reply.text);
                if (code || data.ok !== true || (!page.clearing && !Array.isArray(data.days))) throw Error();
                page.days = page.clearing ? [] : data.days;
                page.loaded = true;
            } catch (_) {
                page.issue = page.clearing ? Tr.t("activityPage.failedClearHistory") : Tr.t("activityPage.failedLoad");
            }
        }
    }

    SettingsGroup {
        heading: Tr.t("activityPage.time")
        icon: "clock"
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [[1,Tr.t("common.today")],[7,Tr.t("activityPage.week")],[30,Tr.t("activityPage.month")]]
                ActionButton {
                    required property var modelData
                    text: modelData[1]
                    selected: page.period === modelData[0]
                    onClicked: {
                        page.period = modelData[0];
                        page.limit = 8;
                    }
                }
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                leadingGlyph: "reset"
                Accessible.name: Tr.t("activityPage.refresh")
                enabled: !page.busy
                onClicked: page.request(false)
            }
        }
        PageText {
            visible: !!page.issue
            text: page.issue
            color: Tokens.warning
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        PageText {
            visible: page.loaded && !!page.report.total
            text: page.duration(page.report.total)
            font.family: Tokens.numberFont
            font.pixelSize: Tokens.title + 12
            font.weight: Font.DemiBold
            color: Tokens.text
        }
        PageText {
            visible: !page.report.total && !page.issue
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: !page.loaded ? Tr.t("common.loading") : !page.link.activityTracking ? Tr.t("activityPage.offSelect")
                : Tr.t("activityPage.dataNo")
        }
        RowLayout {
            visible: page.period > 1 && !!page.report.total
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: page.report.bars
                Item {
                    id: bar
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 112
                    readonly property bool today: index === page.period - 1
                    Rectangle {
                        anchors.bottom: number.top
                        anchors.bottomMargin: 8
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(40,bar.width)
                        height: Math.max(3,80 * bar.modelData.seconds / page.report.peak)
                        radius: Math.min(6,width / 2)
                        color: !bar.modelData.seconds ? Tokens.track : Qt.alpha(Tokens.accent, hover.hovered || bar.today ? 1 : 0.6)
                    }
                    PageText {
                        id: number
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        visible: page.period === 7 || bar.today || bar.index % 5 === 0
                        font.family: Tokens.numberFont
                        font.features: ({"tnum":1})
                        text: bar.modelData.day
                        color: bar.today ? Tokens.accent : Tokens.muted
                    }
                    HoverHandler { id: hover }
                    Hint { showing: hover.hovered; text: bar.modelData.date + " · " + page.duration(bar.modelData.seconds) }
                }
            }
        }
    }
    SettingsGroup {
        visible: page.report.rows.length > 0
        heading: Tr.t("common.apps")
        icon: "window"
        Repeater {
            model: page.report.rows.slice(0,page.limit)
            RowLayout {
                id: row
                required property var modelData
                readonly property var app: DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(modelData.app) : null
                readonly property real fraction: modelData.seconds / Math.max(1,page.report.total)
                Layout.fillWidth: true
                spacing: 12
                Item {
                    implicitWidth: 28
                    implicitHeight: 28
                    Image {
                        id: icon
                        anchors.fill: parent
                        source: row.app?.icon ? Quickshell.iconPath(row.app.icon,true) : ""
                        sourceSize: Qt.size(32,32)
                    }
                    Glyph { anchors.centerIn: parent; visible: icon.status !== Image.Ready; kind: "window"; ink: Tokens.muted }
                }
                PageText {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 150
                    text: row.app?.name || row.modelData.app
                    color: Tokens.text
                    font.pixelSize: Tokens.body
                    HoverHandler { id: nameHover }
                    Hint { showing: nameHover.hovered; text: row.modelData.app }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 200
                    implicitHeight: 6
                    radius: 3
                    color: Tokens.track
                    Rectangle {
                        width: Math.max(3,parent.width * row.fraction)
                        height: parent.height
                        radius: parent.radius
                        color: Tokens.accent
                    }
                }
                PageText {
                    Layout.preferredWidth: 56
                    horizontalAlignment: Text.AlignRight
                    font.family: Tokens.numberFont
                    font.features: ({"tnum":1})
                    text: row.fraction < 0.01 ? "< 1 %" : Math.round(row.fraction * 100) + " %"
                }
                PageText {
                    Layout.preferredWidth: 108 + Math.max(0, Tokens.delta) * 8
                    horizontalAlignment: Text.AlignRight
                    font.family: Tokens.numberFont
                    font.features: ({"tnum":1})
                    text: page.duration(row.modelData.seconds)
                    color: Tokens.text
                }
            }
        }
        ActionButton {
            visible: page.report.rows.length > page.limit
            text: Tr.t("activityPage.show")
            onClicked: page.limit += 12
        }
    }
    SettingsGroup {
        heading: Tr.t("activityPage.storageData")
        icon: "history"
        description: Tr.t("activityPage.hoshiraTimeApps")
        SettingToggle {
            text: Tr.t("common.time")
            current: page.link.activityTracking
            onEdited: state => page.link.setOption("activity_tracking",state)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: page.days.some(day => Object.keys(day.apps).length > 0)
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: page.confirming ? Tr.t("activityPage.deleteHistoryQuestion") : Tr.t("activityPage.history")
            }
            ActionButton {
                visible: page.confirming
                text: Tr.t("common.cancel")
                onClicked: page.confirming = false
            }
            ActionButton {
                objectName: "clearActivity"
                text: page.confirming ? Tr.t("common.delete") : Tr.t("common.clear")
                leadingGlyph: "trash"
                enabled: !page.busy
                onClicked: {
                    if (page.confirming) page.request(true);
                    else page.confirming = true;
                }
            }
        }
    }
}
