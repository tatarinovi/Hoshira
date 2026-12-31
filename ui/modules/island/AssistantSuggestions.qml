pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../services"
import "../../design"

// Keep focus and the IME in the inputField while navigating the suggestions.
PopupSurface {
    id: popup
    required property AssistantService service
    required property TextArea inputField
    required property real availableHeight
    signal submit()
    property bool dismissed: false
    readonly property string prefix: inputField.text.slice(0,inputField.cursorPosition)
    readonly property bool shell: inputField.text.trim().startsWith("!")
    readonly property string token: {
        if (!inputField.activeFocus || inputField.inputMethodComposing || dismissed || shell || !service.idle) return "";
        if (inputField.selectionStart !== inputField.selectionEnd) return "";
        if (/^\/[^\s/]*$/.test(prefix) && inputField.cursorPosition === inputField.length) return prefix;
        return prefix.match(/(?:^|\s)(@[^\s@]*)$/)?.[1] || "";
    }
    readonly property bool mention: token.startsWith("@")
    readonly property var choices: {
        if (!token) return [];
        if (mention) return service.context.results;
        const query = token.slice(1).toLowerCase();
        if (!query) return service.commands;
        const matches = service.commands.filter(c=>c.name.toLowerCase().includes(query)
            || (c.description || "").toLowerCase().includes(query));
        return matches.sort((a,b)=>Number(b.name.toLowerCase().startsWith(query))-Number(a.name.toLowerCase().startsWith(query)));
    }
    readonly property int rowHeight: Math.max(38,Tokens.body+24)
    visible: !!token && availableHeight >= rowHeight + 16
    height: Math.max(0, Math.min(availableHeight, Math.max(1,Math.min(6,list.count))*rowHeight+16))
    onTokenChanged: if (token.startsWith("@")) service.context.search(token.slice(1))
    onChoicesChanged: list.currentIndex = 0

    function choose(index: int, complete: bool): void {
        const row = choices[index];
        if (!row) return;
        const start = inputField.cursorPosition-token.length;
        const end = inputField.cursorPosition;
        const isMention = mention;
        const replacement = isMention ? service.context.select(row) : "/" + row.name;
        if (!replacement && row.kind !== "agent") return;
        inputField.remove(start,end);
        inputField.insert(start,replacement + (!isMention && (complete || row.hint) ? " " : ""));
        inputField.forceActiveFocus();
        dismissed = true;
        if (!isMention && !complete && !row.hint) submit();
    }
    function navigate(key: int): bool {
        if (!visible) return false;
        if (key === Qt.Key_Escape) dismissed = true;
        else if (key === Qt.Key_Up) list.decrementCurrentIndex();
        else if (key === Qt.Key_Down) list.incrementCurrentIndex();
        else if (key === Qt.Key_Tab || key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (!list.count) return key === Qt.Key_Tab;
            choose(Math.max(0,list.currentIndex),key === Qt.Key_Tab);
        } else return false;
        return true;
    }
    IslandLabel {
        visible: list.count === 0
        anchors.centerIn: parent
        color: Tokens.muted
        text: popup.mention ? Tr.t("assistantSuggestions.noMatches") : Tr.t("assistantSuggestions.noCommands")
    }
    ListView {
        id: list
        objectName: "assistantSuggestions"
        anchors.fill: parent
        anchors.margins: 8
        clip: true
        keyNavigationWraps: true
        highlightMoveDuration: Tokens.fade
        model: popup.choices
        ScrollBar.vertical: ScrollBar {}
        delegate: AbstractButton {
            id: entry
            HoverHandler { enabled: entry.enabled; cursorShape: Qt.PointingHandCursor }
            required property int index
            required property var modelData
            width: list.width
            visible: y < list.contentY+list.height && y+height > list.contentY
            height: popup.rowHeight
            leftPadding: 10
            rightPadding: 12
            text: (popup.mention ? "@" : "/") + modelData.name
            focusPolicy: Qt.NoFocus
            hoverEnabled: true
            onClicked: popup.choose(index,false)
            background: Rectangle {
                radius: Tokens.radius
                color: entry.ListView.isCurrentItem ? Tokens.hover : entry.hovered ? Tokens.surface : "transparent"
            }
            contentItem: RowLayout {
                spacing: 10
                Glyph {
                    kind: entry.modelData.kind === "directory" ? "folder" : entry.modelData.kind === "file" ? "file" : "code"
                    size: 18
                    ink: Tokens.accent
                }
                IslandLabel {
                    text: entry.text
                    Layout.maximumWidth: popup.mention ? list.width-75 : list.width*0.4
                    Layout.fillHeight: true
                    verticalAlignment: Text.AlignVCenter
                    lineHeight: 1
                    wrapMode: Text.NoWrap
                    elide: Text.ElideMiddle
                    color: entry.ListView.isCurrentItem ? Tokens.accent : Tokens.text
                    font.pixelSize: Tokens.body
                    font.weight: Font.DemiBold
                }
                IslandLabel {
                    Layout.fillWidth: true
                    color: Tokens.muted
                    horizontalAlignment: Text.AlignRight
                    Layout.fillHeight: true
                    verticalAlignment: Text.AlignVCenter
                    lineHeight: 1
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    text: entry.modelData.description || entry.modelData.hint || ""
                }
            }
        }
    }
}
