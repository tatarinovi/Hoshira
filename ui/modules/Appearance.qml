pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        {key: "ui", initial: "Onest", title: Tr.t("common.body"), sample: Tr.t("appearance.typeSample"), family: Tokens.uiFont},
        {key: "heading", initial: "", title: Tr.t("common.titles"), sample: Tr.t("common.desktop"), family: Tokens.headingFont},
        {key: "numbers", initial: "Inter", title: Tr.t("common.digits"), sample: "18:42  ·  86 %", family: Tokens.numberFont},
        {key: "mono", initial: "", title: Tr.t("common.monospace"), sample: "let id = 0x1F;", family: Tokens.monoFont}
    ]
    readonly property var combinations: {
        const mono = ["JetBrains Mono", "Hack", "DejaVu Sans Mono"].find(name => Tokens.families.includes(name)) ?? null;
        const serif = ["Noto Serif", "Liberation Serif", "DejaVu Serif"].find(name => Tokens.families.includes(name));
        const items = [
            {title: Tr.t("display.hoshira"), fonts: {ui: "Onest", numbers: "Inter"}},
            {title: Tr.t("appearance.compact"), fonts: {ui: "Inter", heading: "Onest", numbers: "Inter", mono: mono}}
        ];
        if (serif)
            items.push({title: Tr.t("appearance.portrait"), fonts: {ui: "Onest", heading: serif, numbers: "Onest", mono: mono}});
        items.push({title: Tr.t("stylePage.expressive"),
            fonts: {ui: "Roboto", heading: "Roboto", numbers: "Roboto", mono: "Roboto Mono"}});
        return items;
    }
    property var monoFamilies: []
    FontInfo { id: probe }
    function fallback(key: string): string {
        return key === "mono" ? Tr.t("common.systemMasculine") : Tr.t("appearance.primary");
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
                text: Tr.t("common.fonts")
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
                            combo.modelData.fonts.numbers, combo.modelData.fonts.mono || Tr.t("common.systemMasculine")].join("  ·  ")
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
    }
    RowLayout {
        visible: !!appearance.editing
        ActionButton {
            text: Tr.t("common.back")
            leadingGlyph: "back"
            onClicked: appearance.editing = ""
        }
        Field {
            id: search
            Layout.fillWidth: true
            placeholderText: Tr.t("appearance.searchFont")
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
        Sample { visible: list.count === 0; text: Tr.t("appearance.fontsFound") }
    }
}
