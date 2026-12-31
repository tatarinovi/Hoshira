pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
                    if (job.command[2] === "set") page.feedback = Tr.t("common.changesSaved");
                } catch (e) { page.issue = Tr.t("effects.failedGetSettings"); }
            }
        }
    }
    RowLayout {
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.issue || page.feedback || "cfg/animation.kdl"
            color: page.issue ? Tokens.warning : Tokens.muted
        }
        ActionButton { text: Tr.t("common.refresh"); enabled: !job.running && !page.dirty; onClicked: page.run(["get"]) }
    }
    ColumnLayout {
        visible: !!page.dataSet.revision
        enabled: !job.running
        Layout.fillWidth: true
        spacing: 16
        SettingsGroup {
            heading: page.fork ? Tr.t("common.springMotion") : Tr.t("common.blur")
            icon: page.fork ? "biri" : "effects"
            description: page.fork ? Tr.t("effects.windows") : Tr.t("effects.onlyBlur")
            SettingToggle {
                visible: page.fork
                text: Tr.t("effects.window")
                current: !!page.dataSet.elastic
                onEdited: state => page.write("elastic", state ? 1 : 0)
            }
            Repeater {
                model: page.fork ? [[Tr.t("common.stiffness"),"stiffness",10,150,1,36],[Tr.t("common.damping"),"damping",1,25,0.5,6.5],
                    [Tr.t("common.connectPoints"),"coupling",0,500,1,100]] : [[Tr.t("common.blurIntensity"),"blur",0,12,0.5,3]]
                EffectRange { visible: !page.fork || !!page.dataSet.elastic }
            }
        }
        SettingsGroup {
            visible: page.fork && !!page.dataSet.elastic
            heading: Tr.t("effects.respondToMotion")
            icon: "mouse"
            Repeater {
                model: [[Tr.t("effects.feedback"),"pointer",0,10,0.1,2],[Tr.t("effects.down"),"pull",0,50,0.5,0],
                    [Tr.t("effects.motionStrength"),"gain",0,32,0.1,8],[Tr.t("effects.damping"),"decay",0,30,0.1,2.8]]
                EffectRange {}
            }
        }
        SettingsGroup {
            heading: Tr.t("effects.filters")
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
