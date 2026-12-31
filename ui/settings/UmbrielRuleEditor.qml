pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "UmbrielRuleFields.js" as Rules

ColumnLayout {
    id: editor
    required property var rule
    required property int section
    signal edited(var next)
    readonly property var group: Rules.sections[section]
    Layout.fillWidth: true
    spacing: 16

    SettingsGroup {
        visible: editor.section === 0
        heading: Tr.t("umbrielRuleEditor.matches")
        icon: "rules"
        description: Tr.t("umbrielRuleEditor.enterExampleFirefoxId")
        Repeater {
            model: editor.section === 0 ? Rules.patterns : []
            ColumnLayout {
                id: condition
                required property var modelData
                readonly property string path: "match." + modelData[0]
                readonly property var patterns: Rules.array(Rules.read(editor.rule,path))
                property bool extra: false
                readonly property bool inverted: patterns.length === 1 && Rules.excluded(patterns[0])
                Layout.fillWidth: true

                function modify(index: int, pattern: string): void {
                    const values = patterns.slice();
                    if (pattern) values[index] = pattern;
                    else values.splice(index,1);
                    extra = false;
                    editor.edited(Rules.change(editor.rule,path,values.length > 1 ? values : values[0]));
                }
                RowLayout {
                    Layout.fillWidth: true
                    PageText {
                        Layout.fillWidth: true
                        text: condition.modelData[1]
                        color: Tokens.text
                        wrapMode: Text.Wrap
                    }
                    ActionButton {
                        text: Tr.t("common.exclude")
                        selected: condition.inverted
                        visible: condition.patterns.length === 1 && !condition.extra
                        Accessible.name: text + " · " + condition.modelData[1]
                        onClicked: {
                            const p = condition.patterns[0];
                            condition.modify(0,condition.inverted ? Rules.expression(p) : Rules.exclude(p));
                        }
                    }
                    ActionButton {
                        visible: condition.patterns.length > 0 && !condition.inverted
                        leadingGlyph: "plus"
                        text: Tr.t("common.or")
                        enabled: !condition.extra
                        Accessible.name: Tr.t("umbrielRuleEditor.accessibleName") + condition.modelData[1]
                        onClicked: condition.extra = true
                    }
                }
                Repeater {
                    model: Math.max(1,condition.patterns.length + (condition.extra ? 1 : 0))
                    RowLayout {
                        id: patternRow
                        required property int index
                        readonly property string pattern: condition.patterns[index] ?? ""
                        Layout.fillWidth: true
                        Field {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            objectName: condition.path + "." + patternRow.index
                            Accessible.name: condition.modelData[1]
                            placeholderText: patternRow.index ? Tr.t("umbrielRuleEditor.otherExpression") : Tr.t("umbrielRuleEditor.withoutConditions")
                            text: condition.inverted ? Rules.expression(patternRow.pattern) : patternRow.pattern
                            onTextEdited: condition.modify(patternRow.index,text && condition.inverted ? Rules.exclude(text) : text)
                        }
                        ResetButton {
                            field: condition.modelData[1]
                            hint: Tr.t("umbrielRuleEditor.removeExpression")
                            enabled: !!patternRow.pattern || condition.extra
                            onClicked: condition.modify(patternRow.index,"")
                        }
                    }
                }
            }
        }
    }

    SettingsGroup {
        heading: editor.group[0]
        icon: editor.group[1]
        description: editor.group[2]
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("umbrielRuleEditor.resetRules")
        }
        Repeater {
            model: editor.group[3]
            ColumnLayout {
                id: row
                required property var modelData
                readonly property string path: modelData[0]
                readonly property string title: modelData[1]
                readonly property string kind: modelData[2] ?? "bool"
                readonly property bool numeric: kind === "int" || kind === "float"
                readonly property var value: Rules.read(editor.rule,path)
                readonly property var options: kind === "bool" ? [[true,Tr.t("common.yes")],[false,Tr.t("common.no")]]
                    : kind === "choice" || kind === "many" ? modelData[3] : []
                readonly property bool flag: kind === "bool"
                Layout.fillWidth: true
                spacing: 4

                function setValue(next: var): void {
                    editor.edited(Rules.change(editor.rule,path,next));
                }
                function choose(option: var): void {
                    if (kind !== "many") {
                        setValue(option);
                        return;
                    }
                    const values = Rules.array(value);
                    const next = values.includes(option) ? values.filter(v => v !== option) : values.concat([option]);
                    setValue(path === "match.layout" && !next.length ? null : next);
                }
                RowLayout {
                    Layout.fillWidth: true
                    PageText {
                        text: row.title
                        color: Tokens.text
                        font.pixelSize: Tokens.body
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                        Layout.preferredWidth: 170
                    }
                    Repeater {
                        model: row.flag ? row.options : []
                        Option { Layout.preferredWidth: 60 }
                    }
                    Rectangle {
                        visible: row.kind === "color"
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: 10
                        color: /^#[0-9a-f]{6}/i.test(input.text) ? input.text.slice(0,7) : "transparent"
                        border.color: Tokens.divider
                    }
                    Field {
                        id: input
                        visible: !row.options.length
                        Layout.fillWidth: true
                        Layout.preferredWidth: 220
                        Layout.minimumWidth: 80
                        objectName: row.path
                        Accessible.name: row.title
                        readonly property string displayed: String(row.value ?? "")
                        readonly property real number: Number(text.replace(",","."))
                        readonly property bool valid: !text || (row.numeric
                            ? /^-?\d*([.,]\d+)?$/.test(text) && Number.isFinite(number)
                                && (row.kind !== "int" || Number.isInteger(number))
                                && number >= row.modelData[3] && number <= row.modelData[4]
                            : row.kind === "workspace" && /^\d+$/.test(text) ? number >= 1 && number <= 64
                            : row.kind !== "color" || /^#[\da-f]{6}([\da-f]{2})?$/i.test(text))
                        placeholderText: row.numeric ? row.modelData[3] + " … " + row.modelData[4]
                            : row.kind === "color" ? "#RRGGBBAA" : row.options.length ? "" : row.modelData[3]
                        color: valid ? Tokens.text : Tokens.warning
                        Component.onCompleted: text = displayed
                        onDisplayedChanged: if (!activeFocus || !row.numeric) text = displayed
                        onActiveFocusChanged: if (!activeFocus) text = displayed
                        onTextEdited: {
                            if (!valid) return;
                            const numeric = row.numeric || (row.kind === "workspace" && /^\d+$/.test(text));
                            row.setValue(!text ? null : numeric ? number : text);
                        }
                    }
                    ResetButton {
                        field: row.title
                        hint: row.path === "default_position.x" || row.path === "default_position.y"
                            ? Tr.t("umbrielRuleEditor.removePosition") : Tr.t("umbrielRuleEditor.removeRules")
                        enabled: row.value != null
                        onClicked: row.setValue(null)
                    }
                }
                PageText {
                    Layout.fillWidth: true
                    visible: input.visible && input.activeFocus && !input.valid
                    text: Tr.t("umbrielRuleEditor.value") + input.placeholderText
                    color: Tokens.warning
                    wrapMode: Text.Wrap
                }
                Flow {
                    Layout.fillWidth: true
                    visible: !row.flag && row.options.length > 0
                    spacing: 6
                    Repeater {
                        model: row.flag ? [] : row.options
                        Option {}
                    }
                }
                PageText {
                    Layout.fillWidth: true
                    visible: row.path === "title_bar_buttons" && row.value != null
                    wrapMode: Text.Wrap
                    text: visible ? Rules.array(row.value).map(v => row.options.find(o => o[0] === v)?.[1] ?? v).join(" → ") || Tr.t("umbrielRuleEditor.withoutButtons") : ""
                }
                component Option: ActionButton {
                    required property var modelData
                    text: modelData[1]
                    Accessible.name: row.title + " · " + text
                    selected: Rules.array(row.value).includes(modelData[0])
                    onClicked: row.choose(modelData[0])
                }
            }
        }
    }
}
