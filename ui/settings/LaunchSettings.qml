pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    readonly property var apps: Object.keys(counts).sort((a, b) => counts[b] - counts[a])
    property var counts: ({})
    property bool confirmClear: false
    spacing: 16
    function requestHistory(): void {
        if (link.ready) link.send({v:1,op:"history"});
    }
    Component.onCompleted: requestHistory()
    Connections {
        target: page.link
        function onReadyChanged() { page.requestHistory(); }
        function onUsageChanged() { page.requestHistory(); }
        function onHistoryReceived(history: var) {
            page.counts = history.counts;
            if (!page.apps.length) page.confirmClear = false;
        }
    }
    SettingsGroup {
        heading: Tr.t("launchSettings.launcher")
        icon: "search"
        SettingToggle {
            text: Tr.t("common.startWithRecent")
            current: !!page.prefs.recent_first
            onEdited: state => page.link.setOption("recent_first",state)
        }
        SettingToggle {
            text: Tr.t("common.launchesApps")
            current: page.prefs.record_launches ?? true
            resetValue: true
            onEdited: state => page.link.setOption("record_launches",state)
        }
        PageText {
            Layout.fillWidth:true
            wrapMode: Text.Wrap
            text: Tr.t("launchSettings.appsRecordingHistory")
        }
    }
    Applications { link: page.link; Layout.fillWidth: true }
    SettingsGroup {
        heading: Tr.t("common.launcherHistory")
        icon: "history"
        RowLayout {
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: page.confirmClear ? Tr.t("launchSettings.deleteHistory")
                    : page.apps.length ? Tr.t("launchSettings.apps") + page.apps.length : Tr.t("common.emptyHistory")
            }
            ActionButton { visible:page.confirmClear; text:Tr.t("common.cancel"); onClicked:page.confirmClear=false }
            ActionButton {
                text: page.confirmClear ? Tr.t("common.delete") : Tr.t("common.clearHistory")
                visible: page.apps.length > 0
                onClicked: {
                    if (page.confirmClear) page.link.send({v:1,op:"clear_history"});
                    page.confirmClear=!page.confirmClear;
                }
            }
        }
        Repeater {
            model: page.apps
            RowLayout {
                id: entry
                required property string modelData
                Layout.fillWidth:true
                PageText {
                    Layout.fillWidth:true
                    color:Tokens.text
                    text: DesktopEntries.heuristicLookup(entry.modelData)?.name || entry.modelData
                }
                PageText {
                    font.family: Tokens.numberFont
                    text: String(page.counts[entry.modelData] ?? 0)
                    Accessible.name: Tr.t("launchSettings.accessibleName") + text
                }
                ActionButton {
                    text:Tr.t("common.forget")
                    Accessible.name: Tr.t("launchSettings.launches") + entry.modelData
                    onClicked: page.link.send({v:1,op:"forget_launch",app:entry.modelData})
                }
            }
        }
    }
}
