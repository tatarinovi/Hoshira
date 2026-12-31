pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"

Flow {
    id: picker
    required property var overrides
    property string output: "*"
    readonly property var connected: Quickshell.screens.map(s => s.name).filter(name => !!name)
    readonly property var names: ["*"].concat(connected, Object.keys(overrides).filter(n => n !== "*" && !connected.includes(n)))
    readonly property bool individual: output !== "*" && overrides[output] !== undefined
    signal resetOutput()
    Layout.fillWidth: true
    spacing: Tokens.gap
    onNamesChanged: if (!names.includes(output)) output = "*"
    Repeater {
        model: picker.names
        ActionButton {
            required property string modelData
            width: Math.min(implicitWidth, picker.width)
            text: modelData === "*" ? Tr.t("common.defaultValue") : modelData + (picker.connected.includes(modelData) ? "" : Tr.t("common.disabledSuffix"))
            selected: picker.output === modelData
            onClicked: picker.output = modelData
        }
    }
    ActionButton {
        visible: picker.individual
        text: Tr.t("common.useGeneral")
        onClicked: picker.resetOutput()
    }
}
