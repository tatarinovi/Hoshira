pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    required property CoreLink link
    readonly property bool dirty: filters.dirty
    property bool fork: false
    property var dataSet: ({})
    property string issue: ""
    property string feedback: ""
    spacing: 16
    function run(args: var): void {
        if (job.running) return;
        issue = "";
        feedback = "";
        job.command = [executable,"effects",...args];
        job.running = true;
    }
    function write(key: string, value: real): void {
        run(["set",dataSet.revision,key,String(Number(value.toFixed(2)))]);
    }
    Component.onCompleted: run(["get"])
    Process {
        id: job
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const reply = JSON.parse(text);
                    if (!reply.ok) {
                        page.issue = reply.error.message;
                        return;
                    }
                    if (job.command[4] === "filters" || job.command[2] === "get") filters.draft=null;
                    page.dataSet = reply;
                    if (job.command[2] === "set") page.feedback = "Изменения сохранены";
                } catch (e) { page.issue = "Не удалось получить настройки эффектов."; }
            }
        }
    }
    RowLayout {
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.issue || page.feedback || "Файл cfg/animation.kdl"
            color: page.issue ? Tokens.warning : Tokens.muted
        }
        ActionButton { text: "Обновить"; enabled: !job.running && !page.dirty; onClicked: page.run(["get"]) }
    }
    ColumnLayout {
        visible: !!page.dataSet.revision
        enabled: !job.running
        Layout.fillWidth: true
        spacing: 16
        SettingsGroup {
            heading: page.fork ? "Упругое движение окон" : "Размытие"
            icon: page.fork ? "biri" : "effects"
            description: page.fork ? "При перетаскивании края окна слегка отстают от указателя." : "Размытие применяется к поверхностям, которые его запрашивают."
            SettingToggle {
                visible: page.fork
                text: "Деформировать окно при перетаскивании"
                current: !!page.dataSet.elastic
                onEdited: state => page.write("elastic", state ? 1 : 0)
            }
            Repeater {
                model: page.fork ? [["Жёсткость","stiffness",10,150,1,36],["Затухание","damping",1,25,0.5,6.5],
                    ["Связь точек","coupling",0,500,1,100]] : [["Сила размытия","blur",0,12,0.5,3]]
                EffectRange { visible: !page.fork || !!page.dataSet.elastic }
            }
        }
        SettingsGroup {
            visible: page.fork && !!page.dataSet.elastic
            heading: "Реакция на движение"
            icon: "mouse"
            Repeater {
                model: [["Отклик указателя","pointer",0,10,0.1,2],["Тяга вниз","pull",0,50,0.5,0],
                    ["Усиление движения","gain",0,32,0.1,8],["Спад колебаний","decay",0,30,0.1,2.8]]
                EffectRange {}
            }
        }
        SettingsGroup {
            heading: "Цветовые фильтры"
            icon: "palette"
            visible: page.fork && !!page.dataSet.filters
            BiriFilters {
                id: filters
                saved: page.dataSet.filters ?? ({app:"",kelvin:4000,display:"off",window:"off"})
                windows: page.link.desktop?.windows ?? []
                onApply: values => page.run(["set",page.dataSet.revision,"filters",JSON.stringify(values)])
            }
        }
    }
    component EffectRange: SettingRange {
        required property var modelData
        title: modelData[0]; minimum: modelData[2]; maximum: modelData[3]; step: modelData[4]
        current: page.dataSet[modelData[1]] ?? minimum
        resetValue: modelData[5]
        onEdited: number => page.write(modelData[1],number)
    }
}
