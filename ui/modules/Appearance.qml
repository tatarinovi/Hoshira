pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "../services"
import "../settings" as Settings

ColumnLayout {
    id: appearance
    required property CoreLink link
    property string editing: ""
    readonly property bool fontsChanged: !matches(combinations[0].fonts)
    readonly property var roles: [
        {key: "ui", initial: "Onest", title: "Основной текст", sample: "Съешь ещё этих булочек", family: Tokens.uiFont},
        {key: "heading", initial: "", title: "Заголовки", sample: "Рабочий стол", family: Tokens.headingFont},
        {key: "numbers", initial: "Inter", title: "Цифры", sample: "18:42  ·  86 %", family: Tokens.numberFont},
        {key: "mono", initial: "", title: "Моноширинный", sample: "let id = 0x1F;", family: Tokens.monoFont}
    ]
    readonly property var combinations: {
        const mono = ["JetBrains Mono", "Hack", "DejaVu Sans Mono"].find(name => Tokens.families.includes(name)) ?? null;
        const serif = ["Noto Serif", "Liberation Serif", "DejaVu Serif"].find(name => Tokens.families.includes(name));
        const items = [
            {title: "Sorae", fonts: {ui: "Onest", numbers: "Inter"}},
            {title: "Компактное", fonts: {ui: "Inter", heading: "Onest", numbers: "Inter", mono: mono}}
        ];
        if (serif)
            items.push({title: "Книжное", fonts: {ui: "Onest", heading: serif, numbers: "Onest", mono: mono}});
        return items;
    }
    property var monoFamilies: []
    FontInfo { id: probe }
    function fallback(key: string): string {
        return key === "mono" ? "Системный" : "Как основной";
    }
    function matches(fonts: var): bool {
        return roles.every(role => (link.fonts[role.key] ?? "") === (fonts[role.key] ?? ""));
    }
    enabled: link.ready
    spacing: Tokens.gap
    function apply(name: string): void {
        setFont(editing, name);
        editing = "";
    }
    function setFont(key: string, name: string): void {
        const fonts = Object.assign({}, link.fonts);
        fonts[key] = name || null;
        link.send({v: 1, op: "set", key: "fonts", value: fonts});
    }
    onEditingChanged: {
        search.clear();
        if (editing === "mono" && !monoFamilies.length) {
            monoFamilies = Tokens.families.filter(name => {
                // Bitmap cursor faces have no text metrics and emit Qt warnings.
                if (/\.pcf$/i.test(name)) return false;
                probe.font.family = name;
                return probe.fixedPitch;
            });
        }
        if (editing)
            search.forceActiveFocus();
    }
    onVisibleChanged: if (!visible) editing = ""
    component Sample: Text {
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        color: Tokens.text
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    ColumnLayout {
        visible: !appearance.editing
        Layout.fillWidth: true
        spacing: Tokens.gap
        RowLayout {
            Sample {
                text: "Шрифты"
                font.family: Tokens.headingFont
                font.pixelSize: Tokens.subtitle
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            Repeater {
                model: appearance.combinations
                ActionButton {
                    id: combo
                    required property var modelData
                    text: modelData.title
                    selected: appearance.matches(modelData.fonts)
                    onClicked: appearance.link.send({v: 1, op: "set", key: "fonts", value: modelData.fonts})
                    Hint {
                        showing: combo.hovered || combo.visualFocus
                        text: [combo.modelData.fonts.ui, combo.modelData.fonts.heading || combo.modelData.fonts.ui,
                            combo.modelData.fonts.numbers, combo.modelData.fonts.mono || "Системный"].join("  ·  ")
                    }
                }
            }
        }
        Repeater {
            model: appearance.roles
            RowLayout {
                id: role
                required property var modelData
                Layout.fillWidth: true
                Sample {
                    text: role.modelData.title
                    Layout.preferredWidth: 142
                    color: Tokens.muted
                }
                Sample {
                    objectName: "fontSample-" + role.modelData.key
                    text: role.modelData.sample
                    Layout.fillWidth: true
                    font.family: role.modelData.family
                    font.weight: role.modelData.key === "heading" ? Font.DemiBold : Font.Normal
                    font.pixelSize: role.modelData.key === "heading" ? Tokens.subtitle : Tokens.body
                }
                ActionButton {
                    objectName: "fontChoice-" + role.modelData.key
                    Layout.preferredWidth: 180
                    text: appearance.link.fonts[role.modelData.key] || appearance.fallback(role.modelData.key)
                    trailingGlyph: "next"
                    onClicked: appearance.editing = role.modelData.key
                }
                Settings.ResetButton {
                    field: role.modelData.title
                    hint: role.modelData.initial || appearance.fallback(role.modelData.key)
                    enabled: (appearance.link.fonts[role.modelData.key] ?? "") !== role.modelData.initial
                    onClicked: appearance.setFont(role.modelData.key, role.modelData.initial)
                }
            }
        }
        RowLayout {
            Sample { text: "Непрозрачность фона"; Layout.fillWidth: true }
            Sample {
                font.family: Tokens.numberFont
                text: Math.round(opacitySlider.value) + " %"
            }
            Settings.ResetButton {
                field: "Непрозрачность фона"
                hint: "По умолчанию · 62 %"
                enabled: appearance.link.surfaceOpacity !== 62
                onClicked: appearance.link.send({v: 1, op: "set", key: "surface_opacity", value: 62})
            }
        }
        LevelSlider {
            id: opacitySlider
            Layout.fillWidth: true
            Accessible.name: "Непрозрачность фона"
            to: 100
            stepSize: 1
            value: appearance.link.surfaceOpacity
            onPressedChanged: if (!pressed && Math.round(value) !== appearance.link.surfaceOpacity)
                appearance.link.send({v: 1, op: "set", key: "surface_opacity", value: Math.round(value)})
        }
    }
    RowLayout {
        visible: !!appearance.editing
        ActionButton {
            text: "Назад"
            leadingGlyph: "back"
            onClicked: appearance.editing = ""
        }
        Field {
            id: search
            Layout.fillWidth: true
            placeholderText: "Поиск шрифта"
            Keys.onEscapePressed: appearance.editing = ""
        }
    }
    ListView {
        id: list
        objectName: "fontList"
        visible: !!appearance.editing
        Layout.fillWidth: true
        Layout.preferredHeight: 248
        clip: true
        spacing: 3
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        model: {
            if (!appearance.editing)
                return [];
            const candidates = appearance.editing === "mono" ? appearance.monoFamilies : Tokens.families;
            const families = candidates.filter(name => name.toLowerCase().includes(search.text.trim().toLowerCase()));
            if (appearance.editing !== "ui" && !search.text)
                families.unshift("");
            return families;
        }
        onModelChanged: positionViewAtBeginning()
        delegate: ActionButton {
            id: familyChoice
            required property string modelData
            width: list.width - Tokens.gap
            text: modelData || appearance.fallback(appearance.editing)
            selected: (appearance.link.fonts[appearance.editing] ?? "") === modelData
            onClicked: appearance.apply(modelData)
            contentItem: Sample {
                text: familyChoice.text + (appearance.editing === "mono" ? "    0O 1lI { } =>" : "")
                font.family: familyChoice.modelData || (appearance.editing === "mono" ? "monospace" : Tokens.uiFont)
                verticalAlignment: Text.AlignVCenter
            }
        }
        Sample { visible: list.count === 0; text: "Шрифты не найдены" }
    }
}
