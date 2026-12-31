pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../design"
import "../services"

SettingsGroup {
    id: lens
    required property CoreLink link
    readonly property var options: link.preferences.magnifier ?? ({zoom:200, size:280, shape:"circle", crisp:false})
    objectName: "magnifierSettings"
    enabled: link.ready && !link.needsUpdate
    heading: Tr.t("common.magnifier")
    icon: "search"
    description: link.umbriel ? "" : Tr.t("magnifierSettings.altSwitchEsc")

    function edit(field: string, value: var): void {
        if (!enabled || !visible || options[field] === value) return;
        link.setOption("magnifier", {[field]: value});
    }
    component Note: PageText { Layout.fillWidth: true; wrapMode: Text.Wrap }

    RowLayout {
        visible: lens.link.umbriel
        Layout.fillWidth: true
        spacing: Tokens.gap
        ActionButton {
            objectName: "magnifierToggle"
            text: selected ? Tr.t("magnifierSettings.poweroff") : Tr.t("magnifierSettings.enable")
            selected: lens.link.magnifierActive
            onClicked: lens.link.magnifierAction("toggle")
        }
        Note {
            text: lens.link.magnifierError || Tr.t("magnifierSettings.altMagnifierPress")
            color: lens.link.magnifierError ? Tokens.warning : Tokens.muted
        }
    }
    Process {
        id: lensCheck
        property bool missing: false
        command: ["test", "-x", Quickshell.env("HOME") + "/.local/lib/hoshira/hoshira-magnifier"]
        onExited: code => missing = code !== 0
    }
    onVisibleChanged: if (visible && link.biriDetected && !lensCheck.running) lensCheck.running = true
    Note {
        objectName: "magnifierInstall"
        visible: lens.link.biriDetected && lensCheck.missing
        text: Tr.t("magnifierSettings.connectToolsInstallMagnifierHoshira")
        color: Tokens.warning
    }
    GridLayout {
        Layout.fillWidth: true
        columns: width >= 600 ? 2 : 1
        columnSpacing: 24
        rowSpacing: 8
        SettingChoices {
            Layout.preferredWidth: 380
            title: Tr.t("common.zoom")
            options: [[150,"×1,5"],[200,"×2"],[300,"×3"],[400,"×4"],[600,"×6"],[800,"×8"],[1200,"×12"]]
            current: lens.options.zoom
            initial: 200
            onChosen: value => lens.edit("zoom", value)
        }
        SettingChoices {
            Layout.preferredWidth: 200
            title: Tr.t("magnifierSettings.shape")
            options: [["circle",Tr.t("magnifierSettings.circle")],["square",Tr.t("magnifierSettings.square")]]
            current: lens.options.shape
            onChosen: value => lens.edit("shape", value)
        }
    }
    SettingRange {
        title: Tr.t("magnifierSettings.size")
        minimum: 120
        maximum: 900
        step: 20
        suffix: " px"
        current: lens.options.size
        resetValue: 280
        onEdited: value => lens.edit("size", value)
    }
    SettingToggle {
        text: Tr.t("magnifierSettings.without")
        current: lens.options.crisp
        onEdited: value => lens.edit("crisp", value)
    }
    Note {
        text: lens.link.umbriel
            ? Tr.t("magnifierSettings.umbrielHotKeysCtrl")
            : Tr.t("magnifierSettings.shiftSize")
        color: Tokens.muted
    }
}
