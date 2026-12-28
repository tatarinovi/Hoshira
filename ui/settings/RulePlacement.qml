pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"
import "RuleInfo.js" as RuleInfo

ColumnLayout {
    id: view
    objectName: "rulePlacement"
    required property PresetFile rules
    required property string appId
    required property string previous
    required property string legacy
    signal openRule(string appId)
    signal clearLegacy()
    // Conditional and regex matches cannot predict an app's next window.
    readonly property var matches: appId ? (rules.value ?? []).filter(rule =>
        !rule.readonly && !rule.title && RuleInfo.literal(rule.app) === appId) : []
    readonly property string desk: matches.reduce((value, rule) => rule.workspace || value, "")
    readonly property string output: matches.reduce((value, rule) => rule.output || value, "")
    readonly property bool conflict: !!legacy && !!desk && legacy !== desk
    Layout.fillWidth: true
    spacing: 6
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: !view.appId ? "" : view.rules.issue ? "Не удалось прочитать правила окон."
            : !view.rules.value ? "Загрузка правил…"
            : view.desk || view.output ? "По правилу · " + [view.desk,view.output].filter(Boolean).join(" · ")
            : view.matches.length ? "Правило не задаёт размещение." : "Нет отдельного правила для всех окон приложения."
        visible: !!text
        color: view.rules.issue ? Tokens.warning : Tokens.muted
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        visible: !!view.previous
        color: view.conflict ? Tokens.warning : Tokens.muted
        text: !view.legacy ? "Старое назначение снимется после сохранения."
            : view.conflict ? "Конфликт. При запуске окно может переместиться со стола «" + view.desk + "» на «" + view.legacy + "»."
            : "Старое назначение при запуске · " + view.legacy
    }
    Flow {
        Layout.fillWidth: true
        spacing: 6
        ActionButton {
            visible: !!view.appId
            text: "Правила окон"
            leadingGlyph: "rules"
            trailingGlyph: "next"
            onClicked: view.openRule(view.appId)
        }
        ActionButton {
            visible: !!view.legacy
            text: "Снять назначение"
            onClicked: view.clearLegacy()
        }
    }
}
