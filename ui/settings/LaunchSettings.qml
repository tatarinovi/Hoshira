pragma ComponentBehavior: Bound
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
        heading: "Лаунчер"
        icon: "search"
        SettingToggle {
            text: "Открывать лаунчер на недавних приложениях"
            current: !!page.prefs.recent_first
            onEdited: state => page.link.setOption("recent_first",state)
        }
        SettingToggle {
            text: "Запоминать запуски приложений"
            current: page.prefs.record_launches ?? true
            resetValue: true
            onEdited: state => page.link.setOption("record_launches",state)
        }
        PageText {
            Layout.fillWidth:true
            wrapMode: Text.Wrap
            text: "Частые приложения выше в поиске. При отключении записи история сохранится."
        }
    }
    Applications { link: page.link; Layout.fillWidth: true }
    SettingsGroup {
        heading: "История лаунчера"
        icon: "history"
        RowLayout {
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: page.confirmClear ? "Удалить историю и счётчики запусков?"
                    : page.apps.length ? "Приложений в истории · " + page.apps.length : "История пуста"
            }
            ActionButton { visible:page.confirmClear; text:"Отмена"; onClicked:page.confirmClear=false }
            ActionButton {
                text: page.confirmClear ? "Удалить" : "Очистить историю"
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
                    Accessible.name: "Запусков · " + text
                }
                ActionButton {
                    text:"Забыть"
                    Accessible.name: "Забыть запуски " + entry.modelData
                    onClicked: page.link.send({v:1,op:"forget_launch",app:entry.modelData})
                }
            }
        }
    }
}
