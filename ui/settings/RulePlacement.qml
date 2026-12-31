pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        !rule.excludes?.length && RuleInfo.matchesId(rule,appId)) : []
    readonly property string desk: matches.reduce((value, rule) => rule.workspace || value, "")
    readonly property string output: matches.reduce((value, rule) => rule.output || value, "")
    readonly property bool conflict: !!legacy && !!desk && legacy !== desk
    Layout.fillWidth: true
    spacing: 6
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: !view.appId ? "" : view.rules.issue ? Tr.t("rulePlacement.failedReadRulesWindows")
            : !view.rules.value ? Tr.t("rulePlacement.loadingRules")
            : view.desk || view.output ? Tr.t("rulePlacement.byRule") + [view.desk,view.output].filter(Boolean).join(" · ")
            : view.matches.length ? Tr.t("rulePlacement.rule") : Tr.t("rulePlacement.noRulesWindowsApps")
        visible: !!text
        color: view.rules.issue ? Tokens.warning : Tokens.muted
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        visible: !!view.previous
        color: view.conflict ? Tokens.warning : Tokens.muted
        text: !view.legacy ? Tr.t("rulePlacement.oldBindingRemoved")
            : view.conflict ? Tr.t("rulePlacement.window") + view.desk + Tr.t("rulePlacement.betweenQuotes") + view.legacy + "»."
            : Tr.t("rulePlacement.oldBindingPrefix") + view.legacy
    }
    Flow {
        Layout.fillWidth: true
        spacing: 6
        ActionButton {
            visible: !!view.appId
            text: Tr.t("common.windowRules")
            leadingGlyph: "rules"
            trailingGlyph: "next"
            onClicked: view.openRule(view.appId)
        }
        ActionButton {
            visible: !!view.legacy
            text: Tr.t("rulePlacement.removeBinding")
            onClicked: view.clearLegacy()
        }
    }
}
