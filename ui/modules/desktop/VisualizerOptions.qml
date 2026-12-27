pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

ColumnLayout {
    id: options
    required property var spec
    required property int screenWidth
    required property int screenHeight
    required property var indices
    required property int selected
    signal pick(int index)
    signal remember()
    signal change(var patch)
    property int tab: 0
    readonly property string style: spec?.visualizer_style ?? "wave"
    readonly property bool edge: style === "aura" || style === "frame"
    readonly property int current: indices.indexOf(selected)
    readonly property var styles: [
        ["curtain","Занавес"], ["wave","Волна"], ["ribbon","Лента"], ["line","Линия"],
        ["bars","Столбики"], ["split","Зеркало"], ["segments","Сегменты"],
        ["dots","Точки"], ["radial","Лучевая"], ["orb","Сфера"], ["spiral","Спираль"],
        ["frame","Рамка"], ["aura","Аура"]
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
            model: ["Стиль", "Положение", "Реакция"]
            ActionButton {
                required property string modelData
                required property int index
                objectName: "visualizer_tab_" + index
                text: modelData
                selected: options.tab === index
                onClicked: options.tab = index
            }
        }
        Item { Layout.fillWidth: true }
        SwitchButton { key: "gradient"; text: "Градиент" }
        RowLayout {
            visible: options.indices.length > 1
            ActionButton {
                leadingGlyph: "back"
                Accessible.name: "Предыдущий визуализатор"
                enabled: options.current > 0
                onClicked: options.pick(options.indices[options.current - 1])
            }
            LabelText { text: (options.current + 1) + " / " + options.indices.length }
            ActionButton {
                leadingGlyph: "next"
                Accessible.name: "Следующий визуализатор"
                enabled: options.current + 1 < options.indices.length
                onClicked: options.pick(options.indices[options.current + 1])
            }
        }
    }
    GridLayout {
        id: gallery
        visible: options.tab === 0
        Layout.fillWidth: true
        columns: 7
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
                enabled: !options.spec?.locked || options.edge === ["frame","aura"].includes(modelData[0])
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
                            preview: true
                            spec: ({visualizer_style: tile.modelData[0], gradient: !!options.spec?.gradient})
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
            SwitchButton { key: "full_width"; text: "На всю ширину" }
            Item { Layout.fillWidth: true }
            Repeater {
                model: [["top","Сверху",0],["center","Посередине",500],["bottom","Снизу",1000]]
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
            Scale { visible: !options.spec?.full_width; key: "width"; caption: "Ширина"; minimum: 180; maximum: Math.min(16384, options.screenWidth); suffix: " px" }
            Scale { key: "height"; caption: "Высота"; minimum: 112; maximum: Math.min(16384, options.screenHeight); suffix: " px" }
            Scale { key: "angle"; caption: "Поворот"; minimum: -180; maximum: 180; suffix: "°" }
            ActionButton {
                leadingGlyph: "reset"
                enabled: !!options.spec?.angle
                Accessible.name: "Сбросить поворот"
                onClicked: options.setOption("angle", 0)
            }
        }
    }
    LabelText {
        Layout.fillWidth: true
        visible: options.tab === 1 && (options.edge || !!options.spec?.locked)
        text: options.spec?.locked ? "Положение закреплено. Снимите закрепление, чтобы изменить размеры и поворот." : "Этот стиль следует краям экрана. Размер и положение определяет монитор."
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
            Scale { key: "gain"; caption: "Чувствительность"; maximum: 300; fallback: 100 }
            Scale { key: "smoothing"; caption: "Сглаживание"; maximum: 100; fallback: 50 }
        }
        RowLayout {
            SwitchButton { key: "idle_wave"; text: "Движение в тишине"; fallback: true }
        }
    }
}
