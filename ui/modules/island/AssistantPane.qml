pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import "../../services"
import "../../settings"
import ".."

FocusScope {
    id: pane
    required property AssistantService service
    required property string timeText
    readonly property bool narrow: width < 600
    readonly property bool dialogOpen: menu.visible || picker.visible || confirmation.visible
    readonly property bool working: service.answering || service.terminal.running
    readonly property bool modal: dialogOpen || hints.visible || working
    readonly property bool canSend: service.idle && (!!editor.text.trim() || !!service.context.attachments.length)
    property int historyOffset: 0
    property string savedDraft: ""
    property bool recalling: false
    readonly property var permission: service.permissions[0] ?? null
    property bool following: true
    function focusInput(): void {
        if (!dialogOpen) editor.forceActiveFocus();
    }
    function follow(): void {
        if (following && !thread.moving && thread.count) thread.positionViewAtEnd();
    }
    function submit(): void {
        if (editor.inputMethodComposing || !canSend) return;
        service.prompt();
        if (!service.draft) editor.clear();
        following = true;
        focusInput();
    }
    function recall(step: int): bool {
        const history = service.inputHistory;
        if (!history.length || editor.selectionStart !== editor.selectionEnd) return false;
        if (editor.lineCount > 1 && (step > 0 ? editor.cursorPosition !== 0 : editor.cursorPosition !== editor.length)) return false;
        if (step < 0 && !historyOffset) return false;
        if (!historyOffset) savedDraft = editor.text;
        historyOffset = Math.min(history.length,historyOffset+step);
        recalling = true;
        editor.clear();
        editor.insert(0,historyOffset ? history[history.length-historyOffset] : savedDraft);
        editor.cursorPosition = editor.length;
        hints.dismissed = true;
        recalling = false;
        return true;
    }
    function stop(): void {
        if (service.terminal.running) service.terminal.cancel();
        else service.cancel();
    }
    function optionName(options: var, value: string, fallback: string): string {
        return options.find(row=>row.id === value)?.name || value || fallback;
    }
    function openFolder(): void {
        picker.browse(picker.fileUrl(service.directory || picker.home),true);
    }
    Component.onCompleted: {
        focusInput();
        editor.cursorPosition = editor.length;
        Qt.callLater(follow);
    }
    Connections {
        target: pane.service
        function onChanged(): void { Qt.callLater(pane.follow); }
        function onSessionIdChanged(): void { pane.following = true; pane.historyOffset = 0; }
        function onMenuRequested(kind: string): void {
            if (kind === "project") pane.openFolder();
            else menu.present(kind);
        }
    }
    Connections {
        target: pane.service.context
        function onPasteText(): void { editor.paste(); }
    }
    Connections {
        target: pane.service.terminal
        function onStarted(): void { editor.clear(); }
    }
    AssistantConfirm {
        id: confirmation
        service: pane.service
        onClosed: pane.focusInput()
    }
    Keys.onEscapePressed: event => {
        if (hints.visible) hints.dismissed = true;
        else if (working) stop();
        else event.accepted = false;
    }
    AssistantMenu {
        modelAnchor: selectors.parent.x + selectors.x + modelButton.x
        selectorTop: selectors.parent.y + selectors.y
        id: menu
        service: pane.service
        onClosed: pane.focusInput()
    }
    PathPicker {
        id: picker
        directoryTitle: Tr.t("assistantPane.projectFolder")
        previewImages: false
        extensions: []
        onChosen: location => pane.service.change({command:"new",directory:picker.pathOf(location)})
        onClosed: pane.focusInput()
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: pane.narrow ? 10 : 16
        spacing: pane.narrow ? 6 : 9
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            RowLayout {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: badge.x - 12
                spacing: 9
                Glyph { visible: !pane.narrow; kind:"code"; size:24; ink: Tokens.accent }
                IslandLabel {
                    lineHeight: 1
                    visible: !pane.narrow || badge.x >= implicitWidth + 62
                    text: Tr.t("display.openCode")
                    font.family: Tokens.headingFont
                    font.weight: Font.DemiBold
                    font.pixelSize: Tokens.subtitle
                }
                Rectangle { visible: !pane.narrow; implicitWidth:1; implicitHeight:17; color:Tokens.divider }
                ActionButton {
                    id: folderButton
                    objectName: "assistantFolder"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 32
                    Layout.maximumWidth: 184
                    leadingGlyph: "folder"
                    text: pane.service.directory ? pane.service.directory.split("/").pop() || "/" : Tr.t("common.withoutProject")
                    Accessible.name: Tr.t("assistantPane.chooseFolderProject")
                    enabled: pane.service.idle
                    onClicked: pane.openFolder()
                    Hint { showing: folderButton.hovered; text: pane.service.directory || Tr.t("assistantPane.chooseFolderProject") }
                }
                Item { Layout.fillWidth:true; Layout.preferredWidth:0 }
            }
            IslandLabel {
                id: badge
                objectName: "assistantClock"
                anchors.centerIn: parent
                lineHeight: 1
                text: pane.timeText
                font.pixelSize: Tokens.subtitle
                font.family: Tokens.numberFont
                font.features: ({"tnum":1})
            }
            Row {
                id: actions
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: pane.narrow ? 0 : 6
                PanelIcon {
                    objectName: "assistantNew"
                    glyph: "plus"
                    text: Tr.t("assistantPane.newChat")
                    enabled: pane.service.idle || !pane.service.running
                    onClicked: {
                        if (pane.service.running) pane.service.change({command:"new",directory:pane.service.directory});
                        else pane.service.startFresh();
                    }
                }
                PanelIcon {
                    objectName: "assistantHistory"
                    glyph: "history"
                    text: Tr.t("assistantPane.history")
                    visible: pane.service.hasHistory
                    enabled: pane.service.idle
                    onClicked: menu.present("history")
                }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Tokens.text,0.12) }
        Item {
            Layout.fillHeight: true
            Layout.fillWidth: true
            Column {
                anchors.centerIn: parent
                width: parent.width
                visible: !thread.count && !pane.permission && !hints.visible && !confirmation.visible
                spacing: 8
                IslandLabel {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: pane.service.connected ? Tr.t("assistantPane.welcome") : pane.service.pending ? Tr.t("assistantPane.connecting") : Tr.t("common.offline")
                    font.family: Tokens.headingFont
                    font.weight: Font.DemiBold
                    font.pixelSize: Tokens.title
                }
                IslandLabel {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: pane.service.directory || Tr.t("assistantPane.selectFolderProjectQuestion")
                    visible: pane.service.connected
                    color: Tokens.muted
                    maximumLineCount: 2
                    elide: Text.ElideMiddle
                }
            }
            ListView {
                id: thread
                objectName: "assistantThread"
                anchors.fill: parent
                clip: true
                spacing: 8
                model: pane.service.messages
                boundsBehavior: Flickable.StopAtBounds
                onMovementEnded: pane.following = atYEnd
                onContentHeightChanged: Qt.callLater(pane.follow)
                ScrollBar.vertical: ScrollBar {}
                delegate: Item {
                    id: message
                    required property int index
                    required property var steps
                    required property bool expanded
                    required property string role
                    required property string body
                    required property string phase
                    readonly property bool user: role === "user"
                    readonly property bool tool: role === "action"
                    readonly property bool shell: role === "local" && !!phase
                    width: thread.width - 8
                    height: tool ? group.height : content.implicitHeight + (user ? 14 : 0)
                    Loader {
                        id: group
                        active: message.tool
                        width: parent.width
                        sourceComponent: AssistantSteps {
                            steps: message.steps
                            phase: message.phase
                            expanded: message.expanded
                            onToggle: {
                                pane.following = false;
                                pane.service.messages.setProperty(message.index,"expanded",!message.expanded);
                            }
                        }
                    }
                    TextMetrics {
                        id: measure
                        font.family: Tokens.uiFont
                        font.pixelSize: Tokens.body + 1
                        text: message.user ? message.body.slice(0,128) : ""
                    }
                    Rectangle {
                        id: surface
                        visible: !message.tool
                        anchors.right: parent.right
                        width: !message.user ? message.width : message.body.includes("\n") || message.body.length > 128
                            ? message.width*0.86 : Math.min(message.width*0.86, Math.max(50,Math.ceil(measure.advanceWidth)+30))
                        height: parent.height
                        color: message.user ? Tokens.accent : "transparent"
                        radius: Tokens.corner(14)
                        ColumnLayout {
                            id: content
                            anchors.verticalCenter: parent.verticalCenter
                            x: message.user ? 12 : 0
                            width: surface.width - 2*x
                            spacing: 7
                            RowLayout {
                                visible: !message.user && !message.tool
                                spacing: 8
                                Glyph { kind:message.shell ? "command" : "code"; size:18; ink:message.phase === "failed" ? Tokens.warning : Tokens.accent }
                                IslandLabel {
                                    lineHeight: 1
                                    text: message.shell ? (message.phase === "failed" ? Tr.t("assistantPane.errorCommands") : Tr.t("common.terminal")) :
                                        message.role === "local" ? Tr.t("assistantPane.help") : "OpenCode"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: Tokens.subtitle
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                AssistantMarkdown {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    source: message.body
                                    role: message.role
                                    shell: message.shell
                                }
                            }
                        }
                    }
                }
            }
            PanelIcon {
                visible: !pane.following && !thread.atYEnd
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                glyph: "down"
                text: Tr.t("assistantPane.latestResponse")
                onClicked: { pane.following = true; pane.follow(); }
            }
        }
        RowLayout {
            visible: !!pane.service.error || pane.working || (!!pane.service.pending && pane.service.connected)
            Layout.fillWidth: true
            IslandLabel {
                Layout.fillWidth: true
                maximumLineCount: 3
                elide: Text.ElideRight
                color: pane.service.error ? Tokens.warning : Tokens.muted
                text: pane.service.error || (pane.service.stopping ? Tr.t("assistantPane.stopping") : pane.permission ? Tr.t("assistantPane.resolution") :
                    pane.service.terminal.running ? Tr.t("assistantPane.command") : pane.service.answering ? Tr.t("assistantPane.running") : Tr.t("common.updating"))
            }
            ActionButton {
                visible: !pane.service.running
                objectName: "assistantReconnect"
                text: Tr.t("common.retry")
                onClicked: pane.service.start()
            }
        }
        Rectangle {
            visible: !!pane.permission
            Layout.fillWidth: true
            implicitHeight: approval.implicitHeight+18
            color: Tokens.surface
            radius: Tokens.radius
            ColumnLayout {
                id: approval
                anchors.centerIn: parent
                width: parent.width - 24
                IslandLabel {
                    Layout.fillWidth: true
                    text: pane.permission?.title || ""
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: pane.permission?.options ?? []
                        ActionButton {
                            required property var modelData
                            objectName: "assistantPermission-"+modelData.id
                            text: modelData.name
                            width: Math.min(implicitWidth,approval.width)
                            onClicked: pane.service.decide(pane.permission.id,modelData.id)
                        }
                    }
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            id: composer
            implicitHeight: Math.max(48,Math.min(132,editor.implicitHeight+16)) + (attachments.visible ? attachments.height+4 : 0)
            AssistantSuggestions {
                id: hints
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.top
                anchors.bottomMargin: Tokens.gap
                availableHeight: composer.y-Tokens.gap
                service: pane.service
                inputField: editor
                onSubmit: pane.submit()
                z: 2
            }
            color: Tokens.expressive ? Tokens.surfaceHighest : Qt.alpha(Tokens.tint,0.7)
            radius: Tokens.corner(19)
            border.width: 1
            border.color: editor.activeFocus ? Qt.alpha(Tokens.accent,0.85) : Tokens.divider
            Behavior on border.color { ColorAnimation { duration: Tokens.fade } }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 4
                ListView {
                    id: attachments
                    objectName: "assistantAttachments"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    visible: count > 0
                    clip: true
                    orientation: ListView.Horizontal
                    spacing: 6
                    model: pane.service.context.attachments
                    onCountChanged: Qt.callLater(positionViewAtEnd)
                    ScrollBar.horizontal: ScrollBar {}
                    delegate: ActionButton {
                        id: chip
                        required property int index
                        required property var modelData
                        objectName: "assistantAttachment-" + index
                        width: Math.min(implicitWidth,attachments.width*0.72)
                        text: modelData.name
                        leadingGlyph: modelData.kind === "directory" ? "folder" : "file"
                        trailingGlyph: "close"
                        Accessible.name: Tr.t("assistantPane.remove") + text
                        Hint { showing: chip.hovered; text: chip.Accessible.name }
                        onClicked: {
                            const reference = "@" + modelData.name;
                            if (modelData.kind !== "image") {
                                const start = editor.text.indexOf(reference);
                                if (start >= 0) {
                                    const end = start+reference.length;
                                    if (end === editor.length || /\s/.test(editor.text[end]))
                                        editor.remove(start,end+(editor.text[end] === " " ? 1 : 0));
                                }
                            }
                            pane.service.context.remove(index);
                            pane.focusInput();
                        }
                    }
                }
                ScrollView {
                    Layout.fillWidth: true
                    Layout.rightMargin: 40
                    Layout.fillHeight: true
                    clip: true
                    TextArea {
                        id: editor
                        padding: 4
                        leftPadding: 5
                        objectName: "assistantPrompt"
                        focus: true
                        text: pane.service.draft
                        onTextChanged: {
                            pane.service.draft = text;
                            if (!pane.recalling) pane.historyOffset = 0;
                            hints.dismissed = false;
                        }
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.PlainText
                        font.family: Tokens.uiFont
                        font.pixelSize: Tokens.subtitle
                        color: Tokens.text
                        placeholderText: pane.service.directory ? Tr.t("assistantPane.askProject") : Tr.t("assistantPane.typeMessage")
                        placeholderTextColor: Tokens.muted
                        selectByMouse: true
                        selectionColor: Tokens.accent
                        selectedTextColor: Tokens.accentInk
                        background: null
                        Keys.onPressed: event => {
                            if (inputMethodComposing) return;
                            if (event.matches(StandardKey.Paste) && !hints.shell) {
                                pane.service.context.paste();
                                event.accepted = true;
                                return;
                            }
                            if (event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return;
                            if (hints.navigate(event.key)) event.accepted = true;
                            else if (event.key === Qt.Key_Tab && pane.service.idle) {
                                pane.service.nextMode();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                                event.accepted = pane.recall(event.key === Qt.Key_Up ? 1 : -1);
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                pane.submit();
                                event.accepted = true;
                            }
                        }
                    }
                }
            }
            PanelIcon {
                id: send
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 8
                implicitWidth: 32
                implicitHeight: 32
                objectName: "assistantSend"
                text: pane.working ? Tr.t("common.stop") : hints.shell ? Tr.t("assistantPane.checkCommand") : Tr.t("common.send")
                glyph: pane.working ? "close" : hints.shell ? "command" : "send"
                enabled: pane.working ? !pane.service.stopping : pane.canSend
                contentItem: Item { Glyph { anchors.centerIn:parent; kind:send.glyph; ink:Tokens.accentInk; size:19 } }
                background: Rectangle { radius:Tokens.radius; color:send.down ? Qt.darker(Tokens.accent,1.1) : Tokens.accent }
                onClicked: if (pane.working) pane.stop(); else pane.submit()
            }
        }
        RowLayout {
            id: selectors
            Layout.fillWidth: true
            spacing: 6
            ActionButton {
                implicitHeight: 32
                objectName: "assistantMode"
                Layout.maximumWidth: pane.narrow ? 94 : 170
                text: pane.optionName(pane.service.modes,pane.service.modeId,Tr.t("common.mode"))
                trailingGlyph: "down"
                enabled: pane.service.idle && pane.service.modes.length > 0
                onClicked: menu.present("mode")
            }
            ActionButton {
                implicitHeight: 32
                id: modelButton
                objectName: "assistantModel"
                Layout.preferredWidth: Math.min(312,implicitWidth)
                Layout.maximumWidth: 312
                Layout.minimumWidth: 52
                text: pane.optionName(pane.service.models,pane.service.modelId,Tr.t("common.model"))
                trailingGlyph: "down"
                enabled: pane.service.idle && pane.service.models.length > 0
                onClicked: menu.present("model")
                Hint { showing: modelButton.hovered; text: pane.service.modelId }
            }
            Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
        }
    }
}
