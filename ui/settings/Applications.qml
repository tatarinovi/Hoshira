pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var hidden: link.preferences.hidden_tray ?? []
    readonly property var trayModel: SystemTray.items
    readonly property var entries: trayModel.values
    readonly property var trayIds: [...new Set(entries.map(it => it.id || it.title).concat(hidden))].filter(Boolean)
    property var counts: ({})
    property bool confirmClear: false
    spacing: 12
    function requestHistory(): void {
        if (link.ready) link.send({v:1,op:"history"});
    }
    Component.onCompleted: requestHistory()
    Connections {
        target: page.link
        function onReadyChanged() { page.requestHistory(); }
        function onUsageChanged() { page.requestHistory(); }
        function onHistoryReceived(history: var) { page.counts = history.counts; }
    }
    SettingsGroup {
        heading: "Системный трей"
        icon: "panels"
        PageText {
            Layout.fillWidth:true
            wrapMode: Text.Wrap
            text: page.trayIds.length ? "Скрытые значки остаются в списке. Приложения продолжают работать." : "Сейчас нет приложений со значками в трее."
        }
        Repeater {
            model: page.trayIds
            SettingToggle {
                required property string modelData
                text: "Скрыть · " + (page.entries.find(it => it.id === modelData)?.title || modelData)
                current: page.hidden.includes(modelData)
                onEdited: state => page.link.setOption("hidden_tray",state ? page.hidden.concat([modelData]) : page.hidden.filter(id => id !== modelData))
            }
        }
    }
    SettingsGroup {
        heading: "История лаунчера"
        icon: "history"
        SettingToggle {
            text: "Запоминать запуски приложений"
            current: page.link.preferences.record_launches ?? true
            resetValue: true
            onEdited: state => page.link.setOption("record_launches",state)
        }
        PageText {
            Layout.fillWidth:true
            wrapMode: Text.Wrap
            text: "Количество запусков влияет на выдачу. Уже записанные данные останутся до очистки."
        }
        RowLayout {
            PageText { Layout.fillWidth:true; text:page.confirmClear ? "Удалить частоты и недавние запуски?" : "Приложений в истории · " + Object.keys(page.counts).length }
            ActionButton { visible:page.confirmClear; text:"Отмена"; onClicked:page.confirmClear=false }
            ActionButton {
                text: page.confirmClear ? "Удалить" : "Очистить историю"
                enabled: Object.keys(page.counts).length>0
                onClicked: {
                    if (page.confirmClear) page.link.send({v:1,op:"clear_history"});
                    page.confirmClear=!page.confirmClear;
                }
            }
        }
        Repeater {
            model: Object.keys(page.counts).sort((a,b)=> page.counts[b]-page.counts[a])
            RowLayout {
                id: entry
                required property string modelData
                Layout.fillWidth:true
                PageText {
                    Layout.fillWidth:true
                    color:Tokens.text
                    text: DesktopEntries.heuristicLookup(entry.modelData)?.name || entry.modelData
                }
                PageText { font.family:Tokens.numberFont; text:String(page.counts[entry.modelData] ?? 0) }
                ActionButton {
                    text:"Забыть"
                    Accessible.name: "Забыть запуски " + entry.modelData
                    onClicked: page.link.send({v:1,op:"forget_launch",app:entry.modelData})
                }
            }
        }
    }
}
