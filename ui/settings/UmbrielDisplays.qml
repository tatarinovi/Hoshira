pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "UmbrielDisplayPlan.js" as Plan

ColumnLayout {
    id: page
    required property var source
    required property var link
    Layout.fillWidth: true
    spacing: 16
    property string selected: ""
    property string issue: ""
    property var outputs: []
    property bool changedDuringEdit: false
    readonly property bool editing: !!source.dirty
    onEditingChanged: if (!editing) changedDuringEdit = false
    readonly property string primary: link.preferences?.primary_output ?? ""
    readonly property var connectors: outputs.map(o => o.name)
    readonly property var monitors: {
        const keys = Object.keys(source.get("output", {}));
        return outputs.map(output => Plan.monitor(output, source, keys));
    }
    readonly property var screens: monitors.filter(m => m.enabled)
    readonly property var current: monitors.find(m => m.name === selected) ?? null
    readonly property var resolutions: [...new Set((current?.modes ?? []).map(Plan.resolution))]
    readonly property var rates: (current?.modes ?? [])
        .filter(m => Plan.resolution(m) === Plan.resolution(current?.mode))
        .sort((a,b) => b.refresh_mhz - a.refresh_mhz)
        .filter((m,i,a) => !i || a[i-1].refresh_mhz !== m.refresh_mhz)
    readonly property var scales: [...new Set([0.25,0.5,0.75,1,1.1,1.2,1.25,1.5,1.75,2,2.5,3,3.5,4,current?.scale ?? 1])].sort((a,b) => a-b)
    readonly property var rotations: ["normal","90","180","270","flipped","flipped-90","flipped-180","flipped-270"]
    readonly property string validationError: {
        if (issue) return issue;
        if (changedDuringEdit) return Tr.t("umbrielDisplays.screensCheck");
        if (!outputs.length) return Tr.t("umbrielDisplays.noConnectedScreens");
        if (!screens.length) return Tr.t("umbrielDisplays.singleScreen");
        if (screens.some((r,i) => screens.some((s,j) => i < j && Plan.overlaps(r,s))))
            return Tr.t("common.displaysOverlap");
        return "";
    }

    // Unlike the text CLI listing, the JSON subscription includes the preferred
    // mode and the identity that takes precedence over a connector in the TOML.
    Process {
        id: events
        command: ["umbriel", "subscribe", "outputs"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const event = JSON.parse(line);
                    if (event.event === "outputs" && Array.isArray(event.data)) page.receive(event.data);
                } catch (_) { page.issue = Tr.t("umbrielDisplays.failedReadParametersScreens"); }
            }
        }
        onExited: if (page.visible) page.issue = Tr.t("umbrielDisplays.noConnectionUmbriel")
    }
    Component.onCompleted: refresh()
    onVisibleChanged: if (visible) refresh(); else events.running = false
    function refresh(): void {
        if (visible && !events.running) events.running = true;
    }
    function receive(rows: var): void {
        const next = rows.filter(o => o.name).sort((a,b) => a.name.localeCompare(b.name));
        if (editing && outputs.length && !source.busy && (outputs.length !== next.length
            || next.some((o,i) => o.name !== outputs[i].name || o.config_name !== outputs[i].config_name)))
            changedDuringEdit = true;
        issue = "";
        outputs = next;
        if (!connectors.includes(selected))
            selected = connectors.includes(primary) ? primary : next.find(o => o.enabled)?.name ?? connectors[0] ?? "";
    }
    function path(field: string, screen = current): var {
        return ["output",screen?.key ?? "",field];
    }
    function edit(field: string, value: var): void {
        if (current) source.set(path(field),value);
    }
    function switchOutput(on: bool): void {
        if (!current || (!on && screens.length < 2)) return;
        if (on && screens.length && (!current.w || !current.h || screens.some(s => Plan.overlaps(s,current))))
            edit("position",[Math.max(...screens.map(s => s.right)),Math.min(...screens.map(s => s.y))]);
        if (!on && current.startup) edit("focus_at_startup",false);
        edit("enabled",on);
    }
    function arrange(vertical: bool): void {
        const order = screens.slice().sort((a,b) => vertical ? a.y - b.y || a.x - b.x : a.x - b.x || a.y - b.y);
        let cursor = 0;
        for (const screen of order) {
            source.set(path("position",screen),vertical ? [0,cursor] : [cursor,0]);
            cursor += vertical ? screen.h : screen.w;
        }
    }
    function startup(state: bool): void {
        if (state) for (const other of monitors)
            if (other.startup && other.name !== selected) source.set(path("focus_at_startup",other),false);
        edit("focus_at_startup",state);
    }
    function chooseResolution(index: int): void {
        const modes = current.modes.filter(m => Plan.resolution(m) === resolutions[index])
            .sort((a,b) => b.refresh_mhz - a.refresh_mhz);
        const next = modes.find(m => m.refresh_mhz === current.mode.refresh_mhz) ?? modes[0];
        if (next) edit("mode",Plan.spec(next));
    }
    DisplayNumbers { id: badges; connectors: page.connectors }
    SettingsGroup {
        heading: Tr.t("common.location")
        icon: "monitor"
        RowLayout {
            Layout.fillWidth: true
            visible: !!page.issue || !page.monitors.length
            PageText {
                Layout.fillWidth: true
                text: page.issue || Tr.t("umbrielDisplays.noDataScreens")
                color: page.issue ? Tokens.warning : Tokens.muted
                wrapMode: Text.Wrap
            }
            ActionButton { text: Tr.t("umbrielDisplays.connectAgain"); visible: !events.running; onClicked: page.refresh() }
        }
        UmbrielDisplayMap {
            visible: screens.length > 0
            enabled: page.source.ready && !page.source.busy && !page.issue
            screens: page.screens
            connectors: page.connectors
            primary: page.primary
            selected: page.selected
            onChosen: name => page.selected = name
            onDropped: (name,position) => {
                if (page.current?.name === name) page.edit("position",position);
            }
        }
        Flow {
            visible: page.connectors.length > 1
            enabled: page.source.ready && !page.source.busy && !page.issue
            spacing: Tokens.gap
            Layout.fillWidth: true
            ActionButton { text: Tr.t("common.showNumbers"); onClicked: badges.identify() }
            ActionButton { text: Tr.t("common.row"); visible: page.screens.length > 1; onClicked: page.arrange(false) }
            ActionButton { text: Tr.t("umbrielDisplays.column"); visible: page.screens.length > 1; onClicked: page.arrange(true) }
        }
        PageText {
            Layout.fillWidth: true
            visible: !page.issue && page.monitors.length > 0 && (page.screens.length > 1 || !!page.validationError)
            color: page.validationError ? Tokens.warning : Tokens.muted
            text: page.validationError || Tr.t("common.dragScreensPosition")
            wrapMode: Text.Wrap
        }
    }
    SettingsGroup {
        visible: !!page.current
        enabled: page.source.ready && !page.source.busy && !page.issue
        heading: page.current?.model || page.selected
        description: page.current?.enabled && page.current?.powered === false ? Tr.t("umbrielDisplays.screen") : ""
        icon: "settings"
        Flow {
            visible: page.connectors.length > 1
            Layout.fillWidth: true
            spacing: Tokens.gap
            Repeater {
                model: page.connectors
                ActionButton {
                    required property string modelData
                    required property int index
                    objectName: "select-" + modelData
                    text: (index + 1) + " · " + modelData + (!page.monitors[index]?.enabled ? Tr.t("common.offSuffix") : "")
                    selected: page.selected === modelData
                    onClicked: page.selected = modelData
                }
            }
        }
        SettingToggle {
            visible: page.monitors.length > 1 || !current
            objectName: "useOutput"
            text: Tr.t("common.useScreen")
            current: page.current?.enabled ?? false
            resetValue: true
            enabled: !current || page.screens.length > 1
            onEdited: state => page.switchOutput(state)
        }
        GridLayout {
            visible: !!page.current?.enabled
            Layout.fillWidth: true
            columns: width > 680 ? 4 : 2
            columnSpacing: 8
            rowSpacing: 8
            Selector {
                title: Tr.t("common.resolution")
                field: "mode"
                options: page.resolutions
                index: page.resolutions.indexOf(Plan.resolution(page.current?.mode))
                onChosen: i => page.chooseResolution(i)
            }
            Selector {
                title: Tr.t("common.frequency")
                field: "mode"
                allowReset: false
                options: page.rates.map(Plan.hz)
                index: page.rates.findIndex(m => m.refresh_mhz === page.current?.mode?.refresh_mhz)
                onChosen: i => page.edit("mode",Plan.spec(page.rates[i]))
            }
            Selector {
                title: Tr.t("common.scale")
                field: "scale"
                allowReset: page.current?.scale !== page.source.inherited(page.path("scale"),1)
                options: page.scales.map(s => Number((s*100).toFixed(2)).toString().replace(".",",") + " %")
                index: page.scales.indexOf(page.current?.scale)
                onChosen: i => page.edit("scale",page.scales[i])
            }
            Selector {
                title: Tr.t("common.rotationPrefix")
                field: "transform"
                allowReset: page.current?.transform !== page.source.inherited(page.path("transform"),"normal")
                options: ["0°","90°","180°","270°",Tr.t("common.mirror"),Tr.t("common.mirror90Degrees"),Tr.t("common.mirror180Degrees"),Tr.t("common.mirror270Degrees")]
                index: page.rotations.indexOf(page.current?.transform)
                onChosen: i => page.edit("transform",page.rotations[i])
            }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: !!page.current?.enabled && page.screens.length > 1
            spacing: 8
            PageText { text: Tr.t("common.coordinates"); Layout.fillWidth: true; color: Tokens.text }
            PageText { text: Tr.t("display.xAxis") }
            Coordinate { axis: "x" }
            PageText { text: Tr.t("display.yAxis") }
            Coordinate { axis: "y" }
            ResetButton {
                field: Tr.t("common.location")
                enabled: !!page.current && page.source.has(page.path("position"))
                onClicked: page.source.reset(page.path("position"))
            }
        }
        SettingToggle {
            visible: !!page.current?.enabled
            text: Tr.t("umbrielDisplays.pointerScreen")
            current: !!page.current?.startup
            onEdited: state => page.startup(state)
        }
        SettingToggle {
            visible: !!page.current?.enabled || current
            text: Tr.t("common.primaryHoshira")
            current: !!page.primary && page.primary === page.selected
            enabled: page.link.ready && !page.link.needsUpdate
            onEdited: state => page.link.setOption("primary_output",state ? page.selected : "")
        }
        ActionButton {
            visible: !!page.primary && !page.connectors.includes(page.primary)
            text: Tr.t("common.primaryScreen") + page.primary
            onClicked: page.link.setOption("primary_output","")
        }
    }
    SettingsGroup {
        heading: Tr.t("umbrielDisplays.frequencyVrr")
        icon: "performance"
        visible: !!page.current?.enabled
        enabled: page.source.ready && !page.source.busy && !page.issue
        description: page.current?.adaptive == null ? Tr.t("umbrielDisplays.screenVrrUnavailable")
            : Tr.t("umbrielDisplays.vrr")
        SettingChoices {
            visible: page.current?.adaptive != null
            title: Tr.t("umbrielDisplays.enableVrr")
            options: [["disabled",Tr.t("common.never")],["always",Tr.t("common.always")],["fullscreen",Tr.t("common.fullScreen")],["fullscreen_any",Tr.t("umbrielDisplays.fullscreenAny")]]
            current: page.current?.vrr ?? "disabled"
            onChosen: value => page.edit("vrr",value)
        }
    }
    component Coordinate: Field {
        required property string axis
        objectName: "position-" + axis
        Layout.preferredWidth: 92
        font.family: Tokens.numberFont
        Accessible.name: Tr.t("common.coordinatePrefix") + axis
        validator: IntValidator { bottom: -100000; top: 100000 }
        text: String(page.current?.[axis] ?? 0)
        onEditingFinished: {
            if (acceptableInput && page.current && Number(text) !== page.current[axis])
                page.edit("position",axis === "x" ? [Number(text), page.current.y] : [page.current.x, Number(text)]);
            text = Qt.binding(() => String(page.current?.[axis] ?? 0));
        }
    }
    component Selector: ColumnLayout {
        id: cell
        required property string title
        required property string field
        required property var options
        required property int index
        property bool allowReset: true
        signal chosen(int row)
        Layout.fillWidth: true
        Layout.preferredWidth: 150
        spacing: 4
        RowLayout {
            PageText { text: cell.title; color: Tokens.text; Layout.fillWidth: true }
            ResetButton {
                field: cell.title
                enabled: cell.allowReset && !!page.current && page.source.has(page.path(cell.field))
                hint: cell.field === "mode" ? Tr.t("umbrielDisplays.resetResolution") : Tr.t("umbrielDisplays.remove")
                onClicked: page.source.reset(page.path(cell.field))
            }
        }
        UmbrielDisplayChoice {
            objectName: cell.title
            Accessible.name: cell.title
            enabled: cell.options.length > 0
            model: cell.options
            currentIndex: cell.index
            onActivated: i => cell.chosen(i)
        }
    }
}
