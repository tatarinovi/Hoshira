pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "../../design"

Column {
    id: group
    required property var steps
    required property string phase
    required property bool expanded
    signal toggle()
    spacing: 3

    function label(kind:string):string {
        return ({read:Tr.t("assistantSteps.readingFile"),edit:Tr.t("assistantSteps.writingFile"),delete:Tr.t("assistantSteps.delete"),move:Tr.t("common.move"),
            search:Tr.t("common.search"),execute:Tr.t("assistantSteps.launchCommands"),fetch:Tr.t("assistantSteps.data"),switch_mode:Tr.t("assistantSteps.switchMode"),
            think:Tr.t("assistantSteps.analysis")})[kind] || Tr.t("common.action");
    }
    function phaseLabel(status:string):string {
        return ({completed:Tr.t("common.done"),failed:Tr.t("common.error"),pending:Tr.t("assistantSteps.queue"),cancelled:Tr.t("common.stopped"),unknown:Tr.t("assistantSteps.without")})[status] || Tr.t("assistantSteps.inProgress");
    }
    // IslandLabel uses paragraph leading. A button needs a single centred line.
    component StepLabel: IslandLabel {
        Layout.fillHeight: true
        verticalAlignment: Text.AlignVCenter
        lineHeight: 1
        wrapMode: Text.NoWrap
    }
    component Line: T.AbstractButton {
        id: line
        required property bool opened
        required property string phase
        property bool header: false
        width: parent.width
        height: 34 + Tokens.delta
        leftPadding: 9
        rightPadding: 9
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        Accessible.name: text + " · " + group.phaseLabel(phase)
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: HoverFill {
            radius: Tokens.radius
            targetColor: line.hovered ? Tokens.hover : line.header ? Tokens.surface : "transparent"
        }
        contentItem: RowLayout {
            spacing: 9
            Glyph {
                size: 16
                kind: line.phase==="failed" ? "close" : line.phase==="completed" ? "check" : "command"
                ink: line.phase==="failed" ? Tokens.warning : Tokens.accent
            }
            StepLabel {
                Layout.fillWidth: true
                text: line.text
                maximumLineCount: 1
                elide: Text.ElideMiddle
            }
            StepLabel {
                text: group.phaseLabel(line.phase)
                font.pixelSize: Tokens.caption
                color: line.phase==="failed" ? Tokens.warning : Tokens.muted
            }
            Glyph {
                kind: "next"
                size: 16
                ink: Tokens.muted
                rotation: line.opened ? 90 : 0
                Behavior on rotation { NumberAnimation { duration: Tokens.hintMotion } }
            }
        }
    }
    Line {
        objectName: "assistantSteps"
        text: Tr.t("assistantSteps.stepsPrefix")+(group.steps?.count ?? 0)
        phase: group.phase
        opened: group.expanded
        header: true
        onClicked: group.toggle()
    }
    Repeater {
        model: group.expanded ? group.steps : null
        delegate: Column {
            id: step
            required property int index
            required property string kind
            required property string detail
            required property string title
            required property string status
            required property bool opened
            x: 14
            width: group.width - x
            readonly property string action: group.label(kind || title)
            Line {
                objectName: "assistantStep-"+step.index
                text: (step.index+1)+".  "+(step.title && step.title!==step.kind && step.title!=="execute" ? step.title : step.action)
                phase: step.status
                opened: step.opened
                onClicked: group.steps.setProperty(step.index,"opened",!step.opened)
            }
            IslandLabel {
                objectName: "assistantDetail-"+step.index
                visible: step.opened
                x: 34
                width: parent.width-x-10
                bottomPadding: 8
                color: Tokens.muted
                wrapMode: Text.Wrap
                text: step.detail || step.action+" · "+group.phaseLabel(step.status)+Tr.t("assistantSteps.opencode")
            }
        }
    }
}
