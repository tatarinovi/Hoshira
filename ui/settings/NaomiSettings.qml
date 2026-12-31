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
    readonly property bool hasChanges: communication.hasChanges
    readonly property bool hiddenByPrivacy: !!prefs.naomi_enabled && link.umbriel && link.conceals("naomi", "")
    readonly property bool threeD: prefs.naomi_3d?.enabled ?? false
    onThreeDChanged: if (visible && !Tokens.reducedMotion) reveal.restart()
    readonly property string output: prefs.naomi_output ?? ""
    readonly property var connected: Quickshell.screens.map(screen => screen.name).filter(Boolean)
    readonly property bool missing: !!output && !connected.includes(output)
    enabled: link.ready && !link.needsUpdate
    spacing: 16

    SettingsGroup {
        heading: Tr.t("naomiSettings.desktop")
        icon: "modules"
        SettingToggle {
            text: Tr.t("common.showNaomi")
            current: page.prefs.naomi_enabled ?? false
            onEdited: value => page.link.setOption("naomi_enabled", value)
        }
        RowLayout {
            id: modelRow
            readonly property string title: Tr.t("naomiSettings.model")
            Layout.fillWidth: true
            spacing: 12
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Tokens.itemHeight + 14
                radius: Tokens.radius
                color: "transparent"
                border.color: Tokens.divider
                Accessible.role: Accessible.Grouping
                Accessible.name: modelRow.title
                RowLayout {
                    anchors.fill: parent
                    spacing: 0
                    Repeater {
                        model: [Tr.t("naomiSettings.model25d"), Tr.t("naomiSettings.model3d")]
                        ActionButton {
                            id: segment
                            required property int index
                            required property string modelData
                            readonly property bool threeD: index === 1
                            readonly property var searchLabels: selected ? [] : threeD
                                ? [Tr.t("common.wardrobe3d"), Tr.t("common.accent3d")]
                                : [Tr.t("common.outfit"), Tr.t("common.baseOutfit")]
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            text: modelData
                            selected: page.threeD === threeD
                            Accessible.role: Accessible.RadioButton
                            onClicked: if (!selected) page.link.setOption("naomi_3d", {enabled: threeD})
                            background: HoverFill {
                                radius: Tokens.radius
                                targetColor: segment.down ? Tokens.selected : segment.selected ? Tokens.panelSelection
                                    : segment.hovered ? Tokens.hover : "transparent"
                                border.width: segment.visualFocus ? 2 : 0
                                border.color: Tokens.focusRing
                            }
                            contentItem: PageText {
                                text: segment.text
                                color: Tokens.text
                                font.pixelSize: Tokens.body
                                font.weight: segment.selected ? Font.DemiBold : Font.Medium
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                Accessible.ignored: true
                            }
                        }
                    }
                }
            }
            ResetButton {
                field: modelRow.title
                hint: Tr.t("naomiSettings.model25d")
                enabled: page.threeD
                onClicked: page.link.setOption("naomi_3d", {enabled: false})
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: page.threeD
            text: Tr.t("naomiSettings.modelFallback")
        }
        PageText {
            visible: page.hiddenByPrivacy
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("naomiSettings.naomiUmbriel")
        }
        ActionButton {
            visible: page.hiddenByPrivacy
            text: Tr.t("naomiSettings.settings")
            onClicked: page.link.openSettingField(26, Tr.t("common.privacy"), -1)
        }
        ActionButton {
            visible: !!page.prefs.naomi_hidden_until
            text: Tr.t("naomiSettings.bringBack")
            leadingGlyph: "reset"
            onClicked: page.link.naomiChat.restore()
        }
    }

    SettingsGroup {
        heading: Tr.t("naomiMenu.wardrobe")
        icon: "palette"
        Item {
            id: contents
            Layout.fillWidth: true
            implicitHeight: page.threeD ? wardrobe3d.implicitHeight : wardrobe25d.implicitHeight
            clip: resize.running
            Behavior on implicitHeight {
                enabled: page.visible && !Tokens.reducedMotion
                NumberAnimation { id: resize; duration: Tokens.settingsReveal; easing.type: Easing.OutCubic }
            }
            NaomiWardrobe25D {
                id: wardrobe25d
                width: parent.width
                visible: !page.threeD
                enabled: visible
                link: page.link
            }
            NaomiWardrobe {
                id: wardrobe3d
                width: parent.width
                visible: page.threeD
                link: page.link
            }
            NumberAnimation {
                id: reveal
                target: contents
                property: "opacity"
                from: 0
                to: 1
                duration: Tokens.settingsFade
            }
        }
    }

    SettingsGroup {
        heading: Tr.t("common.placement")
        icon: "monitor"
        SettingChoices {
            title: Tr.t("common.screenNaomi")
            current: page.output
            options: [["", Tr.t("naomiSettings.activeEnabled")]]
                .concat(page.connected.map(name => [name, name]))
                .concat(page.missing ? [[page.output, page.output + Tr.t("common.disabledSuffix")]] : [])
            onChosen: name => page.link.setOption("naomi_output", name)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: page.missing
            color: Tokens.warning
            text: Tr.t("naomiSettings.connectMonitorSelect")
        }
        SettingRange {
            title: Tr.t("common.sizeNaomi")
            minimum: 60
            maximum: 150
            suffix: " %"
            current: page.prefs.naomi_scale ?? 100
            resetValue: 100
            onEdited: value => page.link.setOption("naomi_scale", Math.round(value))
        }
        SettingToggle {
            text: page.link.umbriel ? Tr.t("common.hideNaomiScreens") : Tr.t("common.hideScreen")
            enabled: page.prefs.privacy?.enabled ?? true
            current: page.prefs.privacy?.naomi ?? true
            resetValue: true
            onEdited: value => page.link.setOption("privacy", {naomi:value})
        }
        PageText {
            visible: page.prefs.privacy?.enabled === false
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Tokens.muted
            text: page.link.umbriel ? Tr.t("naomiSettings.privacyDisabled")
                : Tr.t("naomiSettings.disabledPrivacy")
        }
        SettingToggle {
            text: Tr.t("common.hideFullscreen")
            current: page.prefs.naomi_hide_fullscreen ?? true
            resetValue: true
            onEdited: value => page.link.setOption("naomi_hide_fullscreen", value)
        }
    }
    NaomiCommunication { id: communication; link: page.link }
}
