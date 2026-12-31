pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    required property CoreLink link
    spacing: 16
    property var draft: ({})
    readonly property bool dirty: Object.keys(draft).length > 0
    readonly property var settings: Object.assign({}, source.value ?? {}, draft)

    readonly property bool syncFrame: !!link.preferences.integrations?.frame && !link.integrations.issues?.frame
    function previewColor(field: string, fallback: color): color {
        if (syncFrame) return field.endsWith("_inactive") ? Qt.alpha(Tokens.muted, 0.4) : Tokens.accent;
        const hex = settings[field] ?? "";
        if (!/^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(hex)) return fallback;
        return Qt.alpha(hex.slice(0,7), hex.length === 9 ? parseInt(hex.slice(-2),16) / 255 : 1);
    }
    function setValue(key: string, value: var): void {
        const patch = Object.assign({}, draft);
        if (source.value[key] === value)
            delete patch[key];
        else
            patch[key] = value;
        draft = patch;
    }
    PresetFile {
        id: source
        executable: page.executable
        section: "geometry"
        onAccepted: page.draft = ({})
    }
    SettingsGroup {
        heading: Tr.t("geometry.autoWidth")
        icon: "monitor"
        description: Tr.t("geometry.windowScreenMultiple")
        SettingToggle {
            text: Tr.t("common.widthWindows")
            current: !!page.link.preferences.auto_width
            enabled: page.link.ready && !page.link.needsUpdate
            onEdited: state => page.link.setOption("auto_width", state)
        }
    }
    RowLayout {
        Layout.fillWidth: true
        PageText {
            Layout.fillWidth: true
            text: page.dirty ? Tr.t("common.exists") : source.feedback || "cfg/layout.kdl"
            color: page.dirty || source.feedback ? Tokens.accent : Tokens.muted
        }
        ActionButton {
            text: page.dirty ? Tr.t("common.reset") : Tr.t("common.refresh")
            enabled: !source.busy
            onClicked: source.refresh()
        }
        ActionButton {
            text: Tr.t("common.apply")
            selected: enabled
            enabled: page.dirty && !source.busy
            onClicked: source.save(page.draft)
        }
    }
    PageText {
        Layout.fillWidth: true
        visible: !!source.issue
        text: source.issue
        color: Tokens.warning
        wrapMode: Text.Wrap
        maximumLineCount: 6
    }
    SettingsGroup {
        visible: !!source.value
        heading: Tr.t("common.preview")
        icon: "monitor"
        Rectangle {
            id: preview
            Layout.fillWidth: true
            implicitHeight: 144
            radius: Tokens.radius
            color: Tokens.hover
            clip: true
            Row {
                anchors.centerIn: parent
                spacing: Math.min(60, page.settings.gaps ?? 0)
                Repeater {
                    model: 2
                    Item {
                        id: pane
                        required property int index
                        width: Math.min(210, preview.width * 0.34)
                        height: 88
                        Rectangle {
                            visible: !!page.settings.shadow
                            readonly property real extent: Math.min(20, (page.settings.spread ?? 0) + (page.settings.softness ?? 0) / 5)
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 4
                            width: Math.max(0, pane.width + extent * 2)
                            height: Math.max(0, pane.height + extent * 2)
                            radius: Tokens.radius + Math.max(extent, 0)
                            color: Tokens.panel
                            opacity: 0.55
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: !!page.settings.focus
                            anchors.margins: -Math.min(14, page.settings.focus_width ?? 0)
                            radius: Tokens.radius - anchors.margins
                            color: page.previewColor(pane.index === 0 ? "focus_color" : "focus_inactive", Tokens.accent)
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: Tokens.radius
                            color: pane.index === 0 ? Tokens.panel : Tokens.sidebar
                            border.color: page.previewColor(pane.index === 0 ? "border_color" : "border_inactive", Tokens.muted)
                            border.width: page.settings.border ? Math.min(14, page.settings.border_width ?? 0) : 0
                            PageText {
                                anchors.centerIn: parent
                                text: pane.index === 0 ? Tr.t("common.active") : Tr.t("common.adjacent")
                            }
                        }
                    }
                }
            }
        }
    }
    component ColorRow: PresetText {
        required property string field
        current: page.settings[field] ?? ""
        original: source.value?.[field] ?? ""
        colorPreview: true
        enabled: !page.syncFrame
        hint: "#RRGGBB"
        onEdited: value => page.setValue(field,value)
    }
    component Adjustment: SettingRange {
        id: row
        required property string field
        property int low: 0
        property int high: 64
        current: page.settings[field] ?? 0
        resetValue: source.value?.[field] ?? 0
        resetHint: Tr.t("geometry.asInFile") + resetValue + suffix
        minimum: Math.min(low, source.value?.[field] ?? low)
        maximum: Math.max(high, source.value?.[field] ?? high)
        suffix: " px"
        opacity: enabled ? 1 : 0.5
        onEdited: number => page.setValue(field, number)
    }
    component Toggle: SettingToggle {
        required property string field
        current: !!page.settings[field]
        resetValue: !!source.value?.[field]
        resetHint: Tr.t("common.asInFile")
        onEdited: state => page.setValue(field, state)
    }
    ColumnLayout {
        visible: !!source.value
        enabled: !source.busy
        Layout.fillWidth: true
        spacing: 16
        SettingsGroup {
            heading: Tr.t("common.columns")
            icon: "workspace"
            Adjustment { title: Tr.t("common.betweenWindows"); field: "gaps" }
            PresetChoice {
                title: Tr.t("geometry.center")
                choices: [["never",Tr.t("common.never")],["on-overflow",Tr.t("common.onOverflow")],["always",Tr.t("common.always")]]
                current: page.settings.centering ?? ""
                original: source.value?.centering ?? ""
                onEdited: value => page.setValue("centering",value)
            }
            Toggle { text: Tr.t("geometry.centerSingle"); field: "single_center" }
            PresetText {
                title: Tr.t("geometry.newColumn")
                current: page.settings.initial_width ?? ""
                original: source.value?.initial_width ?? ""
                hint: Tr.t("geometry.selectionApps")
                onEdited: value => page.setValue("initial_width",value)
            }
            PresetText {
                title: Tr.t("geometry.columnWidths")
                current: page.settings.widths ?? ""
                original: source.value?.widths ?? ""
                hint: "33%, 50%, 800"
                onEdited: value => page.setValue("widths",value)
            }
            PageText { Layout.fillWidth: true; wrapMode: Text.Wrap; text: Tr.t("geometry.withoutSizeAppVariantsSpecify") }
        }
        PageText {
            visible: page.syncFrame
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("geometry.bordersWindows")
        }
        SettingsGroup {
            heading: Tr.t("common.focusOutline")
            icon: "window"
            Toggle { text: Tr.t("geometry.show"); field: "focus" }
            Adjustment { title: Tr.t("common.thickness"); field: "focus_width"; enabled: !!page.settings.focus; high: 20 }
            ColorRow { title: Tr.t("geometry.active"); field: "focus_color"; visible: !!page.settings.focus }
            ColorRow { title: Tr.t("geometry.otherOutlines"); field: "focus_inactive"; visible: !!page.settings.focus }
        }
        SettingsGroup {
            heading: Tr.t("common.bordersWindows")
            icon: "panels"
            Toggle { text: Tr.t("geometry.showBorders"); field: "border" }
            Adjustment { title: Tr.t("common.thicknessBorders"); field: "border_width"; enabled: !!page.settings.border; high: 20 }
            ColorRow { title: Tr.t("geometry.border"); field: "border_color"; visible: !!page.settings.border }
            ColorRow { title: Tr.t("geometry.borders"); field: "border_inactive"; visible: !!page.settings.border }
        }
        SettingsGroup {
            heading: Tr.t("common.shadows")
            icon: "effects"
            Toggle { text: Tr.t("common.showShadows"); field: "shadow" }
            Adjustment { title: Tr.t("common.blur"); field: "softness"; enabled: !!page.settings.shadow; high: 100 }
            Adjustment { title: Tr.t("geometry.extension"); field: "spread"; enabled: !!page.settings.shadow; low: -64 }
        }
    }
    Effects { link: page.link; executable: page.executable; Layout.fillWidth: true }
}
