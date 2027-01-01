pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../i18n/Tr.js" as Tr

ColumnLayout {
    id: root
    required property var spec
    signal apply(var keys, string value)
    spacing: 10
    readonly property bool graph: ["graph", "network"].includes(spec.kind)
    readonly property bool music: ["music", "scene"].includes(spec.kind)
    readonly property var fields: ["content_align", "plate_shape", "plate_tone", "plate_shadow", "widget_color",
                                   "cover", "graph_style", "graph_animation", "spectrum_color"]
    component Choices: ColumnLayout {
        id: group
        required property string title
        required property string field
        required property var entries
        Layout.fillWidth: true
        spacing: 5
        Text { color: Tokens.text; font.family: Tokens.uiFont; font.pixelSize: Tokens.body; text: group.title; font.weight: Font.DemiBold }
        Flow {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: [["", Tr.t("common.defaultValue")]].concat(group.entries)
                ActionButton {
                    required property var modelData
                    objectName: "style-" + group.field + "-" + modelData[0]
                    text: modelData[1]
                    selected: (root.spec[group.field] ?? "") === modelData[0]
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: selected
                    onClicked: if (!selected) root.apply([group.field], modelData[0])
                }
            }
        }
    }
    Choices {
        visible: ["clock","note"].includes(root.spec.kind) ||
            (["weather","calendar","music"].includes(root.spec.kind) && !root.spec.face && !root.spec.cover)
        title: Tr.t("widgetEditor.alignment")
        field: "content_align"
        entries: [["left",Tr.t("widgetEditor.left")],["center",Tr.t("common.center")],["right",Tr.t("widgetEditor.right")]]
    }
    Choices {
        visible: root.graph
        title: Tr.t("widgetStyle.graph")
        field: "graph_style"
        entries: [["bars",Tr.t("widgetStyle.bars")],["line",Tr.t("widgetStyle.curve")],
                  ["blocks",Tr.t("widgetStyle.blocks")],["wave",Tr.t("widgetStyle.wave")],["dots",Tr.t("widgetStyle.dots")]]
    }
    Choices {
        visible: root.graph
        title: Tr.t("widgetStyle.motion")
        field: "graph_animation"
        entries: [["scroll",Tr.t("widgetStyle.scroll")],["rise",Tr.t("widgetStyle.rise")],
                  ["flicker",Tr.t("widgetStyle.flicker")],["none",Tr.t("widgetStyle.none")]]
    }
    Choices {
        visible: root.music && !["vinyl","city","turntable"].includes(root.spec.face)
        title: Tr.t("widgetStyle.cover")
        field: "cover"
        entries: [["sharp",Tr.t("widgetStyle.sharp")],["disc",Tr.t("widgetStyle.disc")],
                  ["cubes",Tr.t("widgetStyle.cubes")],["vinyl",Tr.t("widgetEditor.vinyl")]]
    }
    Choices {
        visible: ["scene","visualizer"].includes(root.spec.kind)
        title: Tr.t("widgetStyle.palette")
        field: "spectrum_color"
        entries: [["theme",Tr.t("widgetStyle.theme")],["cover",Tr.t("widgetStyle.cover")],
                  ["hue",Tr.t("widgetStyle.hue")],["mono",Tr.t("widgetStyle.mono")]]
    }
    Choices {
        title: Tr.t("widgetStyle.color")
        field: "widget_color"
        entries: [["wall",Tr.t("widgetStyle.wall")]].concat(root.music ? [["cover",Tr.t("widgetStyle.cover")]] : [])
    }
    RowLayout {
        Field {
            id: hex
            objectName: "widgetHex"
            Layout.fillWidth: true
            placeholderText: Tr.t("widgetStyle.custom") + " · #RRGGBB"
            text: root.spec.widget_color?.startsWith("#") ? root.spec.widget_color : ""
            validator: RegularExpressionValidator { regularExpression: /#[a-fA-F0-9]{6}/ }
            onAccepted: if (setColor.enabled) setColor.clicked()
        }
        Rectangle { implicitWidth: 24; implicitHeight: 24; radius: 12; color: hex.acceptableInput ? hex.text : Tokens.accent }
        ActionButton {
            id: setColor
            text: Tr.t("widgetStyle.apply")
            enabled: hex.acceptableInput && hex.text !== root.spec.widget_color
            onClicked: root.apply(["widget_color"], hex.text)
        }
    }
    Choices {
        title: Tr.t("widgetStyle.shape")
        field: "plate_shape"
        entries: [["square",Tr.t("widgetStyle.square")],["round",Tr.t("widgetStyle.round")],["line",Tr.t("widgetStyle.line")]]
    }
    Choices {
        title: Tr.t("widgetStyle.tone")
        field: "plate_tone"
        entries: [["glass",Tr.t("widgetStyle.glass")],["solid",Tr.t("widgetStyle.solid")],
                  ["tint",Tr.t("widgetStyle.tint")],["clear",Tr.t("widgetStyle.clear")]]
    }
    Choices {
        title: Tr.t("widgetStyle.shadow")
        field: "plate_shadow"
        entries: [["hard",Tr.t("widgetStyle.hard")],["soft",Tr.t("widgetStyle.soft")],["none",Tr.t("widgetStyle.none")]]
    }
    ActionButton {
        objectName: "resetWidgetStyle"
        text: Tr.t("widgetStyle.reset")
        enabled: root.fields.some(key => root.spec[key] !== undefined)
        onClicked: root.apply(root.fields, "")
    }
}
