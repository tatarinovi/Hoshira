pragma ComponentBehavior: Bound
import QtQuick
import "../../services"
import "../../design"

PopupSurface {
    id: menu
    required property NaomiChat chat
    property string section: ""
    readonly property var choices: section === "hide"
        ? [["На 15 минут", "clock", 900], ["На час", "clock", 3600],
           ["До конца дня", "clock", 0], ["До ручного возвращения", "pin", -1]]
        : section === "actions" ? [["Улыбнуться", "chat", "Happy"], ["Удивиться", "info", "Surprised"]]
        : [[chat.latest.length ? "Продолжить диалог" : "Начать диалог", "chat", "quick"],
           ["Вся история", "history", "history"], ["Гардероб", "palette", "wardrobe"]]
          .concat(chat.canReact && chat.persona.reactions ? [["Взаимодействия", "play", "actions"]] : [])
          .concat([["Спрятаться", "clock", "hide"], ["Настройки Наоми", "settings", "settings"]])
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
            text: menu.section === "hide" ? "Спрятаться" : menu.section ? "Взаимодействия" : "Наоми"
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
