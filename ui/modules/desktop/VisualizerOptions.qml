pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

ColumnLayout {
    id: options
    property color accent: Tokens.accent
    property color albumAccent: Tokens.accent
    property color albumSecondary: Tokens.secondaryAccent
    required property var spec
    required property int screenWidth
    required property int screenHeight
    required property var indices
    required property int selected
    signal pick(int index)
    signal remember()
    signal change(var patch)
    property int tab: 0
    onSceneChanged: tab = 0
    readonly property bool scene: spec?.kind === "scene"
    readonly property string style: spec?.visualizer_style ?? "wave"
    readonly property bool edge: style === "aura" || style === "frame"
    readonly property int current: indices.indexOf(selected)
    readonly property var styles: [
        ["curtain",Tr.t("visualizerOptions.curtain")], ["wave",Tr.t("visualizerOptions.wave")], ["ribbon",Tr.t("visualizerOptions.ribbon")], ["line",Tr.t("visualizerOptions.line")],
        ["bars",Tr.t("visualizerOptions.bars")], ["split",Tr.t("visualizerOptions.split")], ["segments",Tr.t("visualizerOptions.segments")],
        ["pixel",Tr.t("visualizerOptions.pixel")], ["dots",Tr.t("visualizerOptions.dots")], ["radial",Tr.t("visualizerOptions.radial")], ["orb",Tr.t("visualizerOptions.orb")], ["spiral",Tr.t("visualizerOptions.spiral")],
        ["frame",Tr.t("common.frame")], ["aura",Tr.t("visualizerOptions.aura")],
        ["flame",Tr.t("visualizerOptions.flame")], ["fall",Tr.t("visualizerOptions.fall")],
        ["ring",Tr.t("visualizerOptions.ring")], ["stars",Tr.t("visualizerOptions.stars")],
        ["city",Tr.t("common.city")], ["rain",Tr.t("wallpapers.rain")]
    ]
    spacing: 8

    function edit(key: string, value: var): void {
        if (!spec || spec[key] === value) return;
        const patch = {};
        patch[key] = value;
        change(patch);
    }
    function setOption(key: string, value: var): void {
        if (!spec || spec[key] === value) return;
        remember();
        edit(key, value);
    }
    component LabelText: Text {
        color: Tokens.text
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.label
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component SwitchButton: ActionButton {
        required property string key
        property bool fallback: false
        objectName: "visualizer_" + key
        selected: options.spec?.[key] ?? fallback
        leadingGlyph: selected ? "check" : ""
        Accessible.role: Accessible.CheckBox
        Accessible.checked: selected
        onClicked: options.setOption(key, !selected)
    }
    component Scale: ColumnLayout {
        id: field
        required property string key
        required property string caption
        required property int maximum
        property int minimum: 0
        property int fallback: 0
        property string suffix: " %"
        Layout.fillWidth: true
        Layout.preferredWidth: 180
        spacing: 2
        RowLayout {
            LabelText { text: field.caption; Layout.fillWidth: true }
            LabelText { text: Math.round(positionSlider.value) + field.suffix; color: Tokens.accent; font.family: Tokens.numberFont }
        }
        LevelSlider {
            id: positionSlider
            objectName: "visualizer_" + field.key
            Layout.fillWidth: true
            Accessible.name: field.caption
            from: field.minimum
            to: Math.max(field.minimum, field.maximum)
            value: options.spec?.[field.key] ?? field.fallback
            stepSize: 1
            onPressedChanged: if (pressed) options.remember()
            onMoved: {
                if (!pressed) options.remember();
                options.edit(field.key, Math.round(value));
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Repeater {
            model: [Tr.t("common.style"), Tr.t("common.position"), Tr.t("visualizerOptions.reaction")]
            ActionButton {
                required property string modelData
                required property int index
                objectName: "visualizer_tab_" + index
                text: modelData
                visible: !options.scene || index !== 1
                selected: options.tab === index
                onClicked: options.tab = index
            }
        }
        Item { Layout.fillWidth: true }
        SwitchButton { visible: !options.spec?.spectrum_color; key: "gradient"; text: Tr.t("visualizerOptions.gradient") }
        RowLayout {
            visible: options.indices.length > 1
            ActionButton {
                leadingGlyph: "back"
                Accessible.name: Tr.t("visualizerOptions.previous")
                enabled: options.current > 0
                onClicked: options.pick(options.indices[options.current - 1])
            }
            LabelText { text: (options.current + 1) + " / " + options.indices.length }
            ActionButton {
                leadingGlyph: "next"
                Accessible.name: Tr.t("visualizerOptions.next")
                enabled: options.current + 1 < options.indices.length
                onClicked: options.pick(options.indices[options.current + 1])
            }
        }
    }
    GridLayout {
        id: gallery
        visible: options.tab === 0
        Layout.fillWidth: true
        columns: options.width < 660 ? 5 : 7
        columnSpacing: 6
        rowSpacing: 6
        Repeater {
            model: options.styles
            AbstractButton {
                id: tile
                required property var modelData
                readonly property bool chosen: options.style === modelData[0]
                objectName: "visualizer_" + modelData[0]
                text: modelData[1]
                enabled: options.scene || !options.spec?.locked || options.edge === ["frame","aura"].includes(modelData[0])
                opacity: enabled ? 1 : 0.45
                Accessible.name: text
                Accessible.role: Accessible.RadioButton
                Accessible.checked: chosen
                Layout.fillWidth: true
                Layout.preferredWidth: 90
                Layout.preferredHeight: 55 + Tokens.label
                hoverEnabled: true
                onClicked: if (!chosen) options.setOption("visualizer_style", modelData[0])
                background: Rectangle {
                    radius: Tokens.radius
                    color: tile.chosen ? Tokens.panelSelection : tile.hovered ? Tokens.hover : Tokens.surface
                    border.color: Tokens.accent
                    border.width: tile.visualFocus || tile.chosen ? 1 : 0
                }
                contentItem: ColumnLayout {
                    spacing: 3
                    Loader {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 5
                        Layout.bottomMargin: 0
                        active: gallery.visible
                        clip: true
                        sourceComponent: AudioVisualizer {
                            accent: options.accent
                            albumAccent: options.albumAccent
                            albumSecondary: options.albumSecondary
                            preview: true
                            spec: ({visualizer_style: tile.modelData[0], gradient: !!options.spec?.gradient, spectrum_color: options.spec?.spectrum_color})
                        }
                    }
                    LabelText {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 6
                        horizontalAlignment: Text.AlignHCenter
                        color: tile.chosen ? Tokens.accent : Tokens.text
                        text: tile.text
                    }
                }
            }
        }
    }
    ColumnLayout {
        visible: options.tab === 1 && !options.edge && !options.spec?.locked
        Layout.fillWidth: true
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            SwitchButton { key: "full_width"; text: Tr.t("visualizerOptions.width") }
            Item { Layout.fillWidth: true }
            Repeater {
                model: [["top",Tr.t("common.top"),0],["center",Tr.t("visualizerOptions.center"),500],["bottom",Tr.t("common.bottom"),1000]]
                ActionButton {
                    required property var modelData
                    objectName: "visualizer_" + modelData[0]
                    text: modelData[1]
                    selected: options.spec?.y === modelData[2]
                    onClicked: options.setOption("y", modelData[2])
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            Scale { visible: !options.spec?.full_width; key: "width"; caption: Tr.t("common.width"); minimum: 180; maximum: Math.min(16384, options.screenWidth); suffix: " px" }
            Scale { key: "height"; caption: Tr.t("common.height"); minimum: 112; maximum: Math.min(16384, options.screenHeight); suffix: " px" }
            Scale { key: "angle"; caption: Tr.t("common.rotationPrefix"); minimum: -180; maximum: 180; suffix: "°" }
            ActionButton {
                leadingGlyph: "reset"
                enabled: !!options.spec?.angle
                Accessible.name: Tr.t("visualizerOptions.reset")
                onClicked: options.setOption("angle", 0)
            }
        }
    }
    LabelText {
        Layout.fillWidth: true
        visible: options.tab === 1 && (options.edge || !!options.spec?.locked)
        text: options.spec?.locked ? Tr.t("visualizerOptions.positionEditSizes") : Tr.t("visualizerOptions.screenSizePositionMonitor")
        wrapMode: Text.Wrap
        color: Tokens.muted
    }
    ColumnLayout {
        visible: options.tab === 2
        Layout.fillWidth: true
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            Scale { key: "gain"; caption: Tr.t("common.sensitivity"); maximum: 300; fallback: 100 }
            Scale { key: "smoothing"; caption: Tr.t("visualizerOptions.smoothing"); maximum: 100; fallback: 50 }
        }
        RowLayout {
            SwitchButton { key: "idle_wave"; text: Tr.t("visualizerOptions.motion"); fallback: true }
        }
    }
}
