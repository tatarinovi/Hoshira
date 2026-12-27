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
    property var original: null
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
                    if (!page.original) page.original = reply.animations;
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
            heading: page.fork ? "Упругое движение окон" : "Скорость и размытие"
            icon: page.fork ? "biri" : "effects"
            description: page.fork ? "При перетаскивании края окна слегка отстают от указателя." : "Множитель 1 сохраняет обычную скорость. Размытие применяется к поверхностям, которые его запрашивают."
            SettingToggle {
                visible: page.fork
                text: "Деформировать окно при перетаскивании"
                current: !!page.dataSet.elastic
                onEdited: state => page.write("elastic", state ? 1 : 0)
            }
            Repeater {
                model: page.fork ? [["Жёсткость","stiffness",10,150,1,36],["Затухание","damping",1,25,0.5,6.5],
                    ["Связь точек","coupling",0,500,1,100]] : [["Длительность анимаций","speed",0.2,3,0.1,1],["Сила размытия","blur",0,12,0.5,3]]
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
        Repeater {
            model: page.fork ? [] : [
                ["Анимации окон","window",true],
                ["Рабочие столы и обзор","workspace",false]
            ]
            SettingsGroup {
                required property var modelData
                readonly property var entries: (page.dataSet.animations ?? []).filter(a => a.name.startsWith("window-") === modelData[2])
                visible: entries.length > 0
                heading: modelData[0]
                icon: modelData[1]
                description: "Для пружин указана жёсткость, для остальных переходов — длительность."
                id: section
                Repeater {
                    model: section.entries
                        SettingRange {
                            required property var modelData
                            readonly property bool spring: modelData.kind==="spring"
                            title: ({"workspace-switch":"Смена стола","window-open":"Открытие окна","window-close":"Закрытие окна",
                                    "horizontal-view-movement":"Прокрутка","window-movement":"Перемещение окна","window-resize":"Размер окна",
                                    "config-notification-open-close":"Сообщение Niri","screenshot-ui-open":"Снимок экрана","overview-open-close":"Обзор"})[modelData.name]
                            minimum: spring ? 1 : 0
                            maximum: spring ? 5000 : 3000
                            suffix: spring ? "" : " мс"
                            current: modelData.value
                            resetValue: page.original?.find(a=>a.name===modelData.name)?.value ?? current
                            resetHint: "При открытии · " + resetValue + suffix
                            onEdited: number => page.write("animation."+modelData.name,number)
                        }
                    }
            }
        }
        PageText {
            visible: !page.fork && !page.dataSet.animations?.length
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "В файле нет переходов с явно заданной длительностью или жёсткостью."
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
