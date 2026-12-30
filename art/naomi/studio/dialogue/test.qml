pragma ComponentBehavior: Bound
import QtQml

// Порядок присваиваний повторяет NaomiChat.send / receive, без процесса и БД.
QtObject {
    id: test
    property int now: 0
    property bool masked: false
    property bool quickBlocked: false
    property bool canReact: true
    property var persona: ({enabled:true, integration:"system", reactions:true})
    property string reaction: "Idle"
    property string error: ""
    property bool busy: false
    property string live: ""
    property var latest: []
    readonly property var tail: latest.length ? latest[latest.length - 1] : null
    signal cleared()
    readonly property NaomiChatBridge bridge: NaomiChatBridge {
        chat: test
        clock: () => test.now
    }

    function expectSpeech(expected: bool): void {
        if (bridge.update({}).speaking !== expected)
            throw Error("Неожиданное состояние речи на " + now + " мс");
    }
    function start(id: int): void {
        busy = true;
        live = "";
        latest = [{id, role:"assistant", text:"", status:"pending"}];
    }
    function finish(status: string, text: string): void {
        latest = [{id:tail.id, role:"assistant", text, status}];
        busy = false;
        live = "";
    }
    Component.onCompleted: {
        try {
            latest = [{id:1, role:"assistant", text:"История", status:"ok"}];
            expectSpeech(false);
            start(2);
            expectSpeech(false);
            live = "А";
            now = 50;
            expectSpeech(true);
            live += "о";
            finish("ok", "Ао");
            now = 170;
            expectSpeech(true);
            now = 250;
            expectSpeech(false);
            start(3);
            live = "Ответ";
            finish("cancelled", live);
            expectSpeech(false);
            start(4);
            live = "Скрытый";
            masked = true;
            masked = false;
            live += " текст";
            finish("ok", "Скрытый текст");
            expectSpeech(false);
            start(5);
            finish("ok", "Готово");
            expectSpeech(true);
            cleared();
            expectSpeech(false);
            start(6);
            live = "Прервано";
            error = "Ошибка";
            expectSpeech(false);
            Qt.exit(0);
        } catch (error) {
            console.error(error, error.stack);
            Qt.exit(1);
        }
    }
}
