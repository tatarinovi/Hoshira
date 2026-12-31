pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import "../../services"
import "../../design"

PopupSurface {
    id: menu
    required property NaomiChat chat
    property string section: ""
    readonly property var choices: section === "hide"
        ? [[Tr.t("naomiMenu.value15Minutes"), "clock", 900], [Tr.t("naomiMenu.oneHour"), "clock", 3600],
           [Tr.t("naomiMenu.untilEndOfDay"), "clock", 0], [Tr.t("naomiMenu.untilManualReturn"), "pin", -1]]
        : section === "actions" ? [[Tr.t("naomiMenu.smile"), "chat", "Happy"], [Tr.t("naomiMenu.surprised"), "info", "Surprised"]]
        : [[chat.latest.length ? Tr.t("naomiMenu.resumeChat") : Tr.t("naomiMenu.startChat"), "chat", "quick"],
           [Tr.t("common.allHistory"), "history", "history"], [Tr.t("naomiMenu.wardrobe"), "palette", "wardrobe"]]
          .concat(chat.canReact && chat.persona.reactions ? [[Tr.t("common.interactions"), "play", "actions"]] : [])
          .concat([[Tr.t("common.hideCharacter"), "clock", "hide"], [Tr.t("naomiMenu.settingsNaomi"), "settings", "settings"]])
    function choose(key: var): void {
        if (typeof key === "number") chat.hide(key);
        else if (["hide", "actions"].includes(key)) section = key;
        else if (["quick", "history"].includes(key)) chat.show(key);
        else if (["wardrobe", "settings"].includes(key)) chat.settings(false, key === "wardrobe");
        else { chat.close(); chat.react(key); }
    }
    implicitWidth: 264 + 6 * Tokens.delta
    implicitHeight: body.implicitHeight + Tokens.gap * 2
    onVisibleChanged: if (!visible) section = ""
    Column {
        id: body
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Tokens.gap }
        spacing: 3
        ActionButton {
            id: heading
            width: parent.width
            leadingGlyph: menu.section ? "back" : ""
            text: menu.section === "hide" ? Tr.t("common.hideCharacter") : menu.section ? Tr.t("common.interactions") : Tr.t("common.naomi")
            enabled: !!menu.section
            opacity: 1
            onClicked: menu.section = ""
            background: Item {}
            contentItem: Text {
                text: heading.text
                verticalAlignment: Text.AlignVCenter
                color: Tokens.accent
                font.family: Tokens.headingFont
                font.pixelSize: Tokens.subtitle
                font.weight: Font.DemiBold
            }
        }
        Repeater {
            model: menu.choices
            ActionButton {
                id: action
                required property var modelData
                width: body.width
                text: modelData[0]
                leadingGlyph: modelData[1]
                trailingGlyph: ["actions", "hide"].includes(modelData[2]) ? "next" : ""
                background: HoverFill { radius: Tokens.radius; targetColor: action.hovered || action.visualFocus ? Tokens.hover : "transparent" }
                contentItem: Text {
                    text: action.text
                    verticalAlignment: Text.AlignVCenter
                    color: Tokens.text
                    elide: Text.ElideRight
                    font.family: Tokens.uiFont
                    font.pixelSize: Tokens.body
                }
                onClicked: menu.choose(modelData[2])
            }
        }
    }
}
