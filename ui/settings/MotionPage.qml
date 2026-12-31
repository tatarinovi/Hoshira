pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../design/Motion.js" as Motion
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    required property string executable
    readonly property bool dirty: compositor.dirty
    readonly property var durations: link.preferences.motion_durations ?? ({})
    readonly property int percent: link.preferences.motion ?? 100
    spacing: 16
    enabled: link.ready && !link.needsUpdate

    function adjust(items: var, scale: real, fixed = -1): void {
        const updated = Object.assign({}, durations);
        for (const item of items) {
            const ms = fixed >= 0 ? fixed : Math.round(item.ms * scale);
            if (ms === item.ms) delete updated[item.key];
            else updated[item.key] = ms;
        }
        link.setOption("motion_durations", updated);
    }

    SettingsGroup {
        heading: Tr.t("common.motionHoshira")
        icon: "effects"
        description: Tr.t("motionPage.cursorSelectionSettings")
        MotionPresets {
            current: page.percent
            onChosen: percent => page.link.setOption("motion", percent)
        }
        MotionValue {
            objectName: "motion"
            title: Tr.t("motionPage.generalDuration")
            maximum: 200
            suffix: " %"
            current: page.percent
            resetValue: 100
            onEdited: value => page.link.setOption("motion", value)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tokens.gamePauseMotion ? Tr.t("motionPage.gameModeAnimations")
                : Tokens.reducedMotion && page.percent > 0 ? Tr.t("motionPage.systemSettingsMotion")
                : Tr.t("motionPage.duration100Go")
        }
        ActionButton {
            objectName: "reset-shell-motion"
            Layout.alignment: Qt.AlignRight
            visible: page.percent !== 100 || Object.keys(page.durations).length > 0
            text: Tr.t("motionPage.resetAnimationsHoshira")
            onClicked: page.link.send({v:1, op:"set", key:"preferences", value:{motion:100, motion_durations:{}}})
        }
    }
    Repeater {
        model: Motion.groups
        SettingsGroup {
            id: block
            required property var modelData
            readonly property var items: modelData.items
            property bool expanded: false
            heading: modelData.title
            icon: modelData.icon
            Flow {
                Layout.fillWidth: true
                spacing: 8
                ActionButton {
                    objectName: "expand-" + block.items[0].key
                    text: block.expanded ? Tr.t("common.collapse") : Tr.t("motionPage.configure") + block.items.length
                    selected: block.expanded
                    onClicked: block.expanded = !block.expanded
                }
                ActionButton { text: Tr.t("common.fast"); onClicked: page.adjust(block.items, 0.65) }
                ActionButton { text: Tr.t("common.smooth"); onClicked: page.adjust(block.items, 1.45) }
                ActionButton {
                    objectName: "disable-" + block.items[0].key
                    text: Tr.t("common.poweroff")
                    onClicked: page.adjust(block.items, 0)
                }
                ActionButton {
                    objectName: "reset-" + block.items[0].key
                    visible: block.items.some(item => page.durations[item.key] !== undefined)
                    text: Tr.t("common.reset")
                    onClicked: page.adjust(block.items, 1)
                }
            }
            Repeater {
                model: block.expanded ? block.items : []
                MotionValue {
                    required property var modelData
                    objectName: modelData.key
                    title: modelData.title
                    current: page.durations[modelData.key] ?? modelData.ms
                    resetValue: modelData.ms
                    onEdited: number => page.adjust([modelData], 1, number)
                }
            }
        }
    }
    CompositorMotion {
        id: compositor
        objectName: "compositor-motion"
        visible: !page.link.umbriel
        executable: page.link.umbriel ? "" : page.executable
    }
}
