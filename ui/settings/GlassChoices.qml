pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: row
    required property url wallpaperUrl
    required property string current
    property bool liquidAvailable: false
    signal chosen(string material)
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
    readonly property string title: Tr.t("common.glass")
    readonly property var options: [
        ["classic", Tr.t("glassChoices.classic"), Tr.t("glassChoices.tintWithout")],
        ["frost", Tr.t("glassChoices.frost"), Tr.t("glassChoices.light")],
        ["lens", Tr.t("glassChoices.lens"), Tr.t("glassChoices.wallpaper")],
        ["prism", Tr.t("glassChoices.prism"), Tr.t("glassChoices.edgeHighlights")],
        ["glow", Tr.t("glassChoices.glow"), Tr.t("glassChoices.glowDetail")]
    ].concat(liquidAvailable ? [["liquid-glass", "Liquid Glass", Tr.t("glassChoices.liquid")]] : [])
    spacing: 8
    Layout.fillWidth: true

    component Sample: Item {
        id: sampleFrame
        required property string material
        Layout.fillWidth: true
        Layout.preferredHeight: 52
        clip: true
        Image {
            id: sample
            anchors.fill: parent
            source: sampleFrame.visible ? row.wallpaperUrl : ""
            asynchronous: true
            retainWhileLoading: true
            sourceSize: Qt.size(360, 180)
            fillMode: Image.PreserveAspectCrop
        }
        Glass {
            anchors.centerIn: parent
            width: Math.max(0, parent.width - 16)
            height: 36
            radius: Tokens.corner(height / 2)
            wallpaper: sample
            material: sampleFrame.material === "liquid-glass" ? "classic" : sampleFrame.material
            Text {
                anchors.centerIn: parent
                text: sampleFrame.material === "liquid-glass" ? "Umbriel" : "18:42"
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.label
                font.weight: Font.DemiBold
                color: Tokens.text
                style: Text.Outline
                styleColor: Tokens.panel
            }
        }
    }

    RowLayout {
        PageText { text: row.title; color: Tokens.text; font.pixelSize: Tokens.body; Layout.fillWidth: true }
        ResetButton {
            field: row.title
            hint: row.options[0][1]
            enabled: row.current !== "classic"
            onClicked: row.chosen("classic")
        }
    }
    Sample {
        visible: row.software
        material: "classic"
    }
    GridLayout {
        Accessible.role: Accessible.Grouping
        Accessible.name: row.title
        Layout.fillWidth: true
        columns: row.liquidAvailable ? (width >= 732 ? 6 : width >= 370 ? 3 : 2) : width >= 525 + Tokens.delta * 24 ? 5 : width >= 336 ? 3 : 2
        columnSpacing: 8
        rowSpacing: 8
        Repeater {
            model: row.options
            ActionButton {
                id: option
                required property var modelData
                readonly property string material: modelData[0]
                objectName: "glass-" + material
                text: modelData[1]
                selected: row.current === material
                Accessible.role: Accessible.RadioButton
                Accessible.description: modelData[2]
                onClicked: row.chosen(material)
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: row.software ? Tokens.itemHeight + 4 : 92 + Tokens.delta
                padding: 6
                contentItem: ColumnLayout {
                    spacing: 5
                    Sample {
                        visible: !row.software
                        material: option.material
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 4
                        Glyph { visible: option.selected; kind: "check"; size: 15; ink: Tokens.accent }
                        PageText {
                            text: option.text
                            color: Tokens.text
                            font.weight: option.selected ? Font.DemiBold : Font.Medium
                        }
                    }
                }
            }
        }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: row.software
            ? (row.current === "classic" ? Tr.t("glassChoices.withoutAvailableOnly")
                : Tr.t("glassChoices.value1Without").arg(row.options.find(o => o[0] === row.current)?.[1] ?? row.current))
            : row.options.find(o => o[0] === row.current)?.[2] ?? ""
    }
}
