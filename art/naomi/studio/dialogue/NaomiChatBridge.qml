pragma ComponentBehavior: Bound
import QtQml
import "dialogue.js" as Dialogue

// Экземпляр для одного представления. Служба по-прежнему владеет диалогом.
QtObject {
    id: bridge
    required property var chat
    property var clock: () => Date.now()
    readonly property var face: Dialogue.NaomiDialogue.create()
    readonly property bool enabled: !!Dialogue.NaomiDialogue.allowed(chat)
    property int offset: 0

    function cancel(): void {
        offset = 0;
        face.cancel();
    }
    function update(input: var): var {
        return face.update(Object.assign({}, input, {chat}), clock());
    }
    onEnabledChanged: if (!enabled) cancel()
    onChatChanged: cancel()

    readonly property Connections observer: Connections {
        target: bridge.chat
        function onBusyChanged(): void {
            const chat = bridge.chat;
            if (chat.busy || !bridge.enabled || !chat.tail || chat.tail.status === "pending")
                bridge.cancel();
            else
                bridge.face.receive({event:"finished", message:chat.tail}, chat, bridge.clock());
        }
        function onTailChanged(): void {
            const chat = bridge.chat;
            if (bridge.enabled && chat.busy && chat.tail?.status === "pending") {
                bridge.offset = 0;
                bridge.face.receive({event:"started", message:chat.tail}, chat, bridge.clock());
            }
        }
        function onLiveChanged(): void {
            const chat = bridge.chat;
            if (!bridge.enabled || !chat.busy || !chat.live) return;
            bridge.face.receive({event:"delta", text:chat.live.slice(bridge.offset)}, chat, bridge.clock());
            bridge.offset = chat.live.length;
        }
        function onCleared(): void { bridge.cancel(); }
        function onErrorChanged(): void { if (bridge.chat.error) bridge.cancel(); }
    }
}
