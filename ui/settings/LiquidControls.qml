pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"
import "../i18n/Tr.js" as Tr

SettingsGroup {
    id: group
    required property CoreLink link
    heading: "Liquid Glass"
    icon: "effects"
    enabled: !link.liquidBusy
    readonly property var defaults: ({blur_radius:0, blur_passes:3, refraction:24,
        bezel:24, dispersion:10, highlight:50, outline:50, tint:"#ffffff0f"})
    readonly property var values: link.liquidControls ?? defaults
    readonly property string rgb: values.tint.slice(0,7)
    readonly property int alpha: parseInt(values.tint.slice(7),16)
    function set(key: string, value: var): void {
        const next = Object.assign({}, values);
        next[key] = value;
        link.updateLiquid(next);
    }
    Repeater {
        model: [
            ["blur_radius",Tr.t("liquid.blur"),0,16," px"],
            ["blur_passes",Tr.t("liquid.passes"),1,5,""],
            ["refraction",Tr.t("liquid.refraction"),-128,128," px"],
            ["bezel",Tr.t("liquid.bezel"),1,256," px"],
            ["dispersion",Tr.t("liquid.dispersion"),0,100," %"],
            ["highlight",Tr.t("liquid.highlight"),0,100," %"],
            ["outline",Tr.t("liquid.outline"),0,100," %"]
        ]
        SettingRange {
            required property var modelData
            readonly property string key: modelData[0]
            objectName: "liquid-" + key
            enabled: key !== "blur_passes" || group.values.blur_radius > 0
            title: modelData[1]
            minimum: modelData[2]
            maximum: modelData[3]
            suffix: modelData[4]
            current: group.values[key]
            resetValue: group.defaults[key]
            onEdited: value => group.set(key, Math.round(value))
        }
    }
    PaletteRow {
        objectName: "liquid-tint"
        title: Tr.t("liquid.tint")
        current: group.rgb
        colors: ["#ffffff","#000000","#172132","#504260",Tokens.accent.toString()]
        onChosen: hex => group.set("tint", hex + group.values.tint.slice(7))
    }
    SettingRange {
        title: Tr.t("liquid.opacity")
        minimum: 0
        maximum: 100
        suffix: " %"
        current: Math.round(group.alpha * 100 / 255)
        resetValue: 6
        onEdited: value => group.set("tint", group.rgb + Math.round(value * 255 / 100).toString(16).padStart(2,"0"))
    }
    RowLayout {
        Layout.fillWidth: true
        PageText {
            Layout.fillWidth: true
            text: Tr.t("liquid.hint")
            wrapMode: Text.Wrap
        }
        ActionButton {
            text: Tr.t("common.reset")
            enabled: Object.keys(group.defaults).some(k => group.values[k] !== group.defaults[k])
            onClicked: group.link.updateLiquid(group.defaults)
        }
    }
}
