pragma ComponentBehavior: Bound
import QtQuick
import "../../services"
import "../../design"

// Selection belongs to this island. Timers, jobs and actions stay in their services.
QtObject {
    id: live
    required property CaptureService recorder
    required property AssistantService assistant
    required property var update
    required property var tasks
    required property bool quiet
    required property bool compact
    readonly property bool decision: !quiet && !!assistant?.needsDecision
    readonly property bool answering: !quiet && !!assistant?.showActivity && assistant.generating
    readonly property var keys: {
        const list = [];
        if (recorder?.recording) list.push("record");
        if (!quiet) {
            if (update) list.push("update");
            if (decision || answering) list.push("assistant");
            for (const entry of tasks) list.push("task:" + entry.key);
        }
        return list;
    }
    required property bool hasWeather
    required property bool hasTrack
    readonly property var cards: keys.concat(["weather"])
    readonly property int count: cards.length
    property string selected: ""
    readonly property int index: Math.max(0, cards.indexOf(selected))
    readonly property var task: selected.startsWith("task:")
        ? tasks.find(entry => "task:" + entry.key === selected) ?? null : null
    readonly property var rotation: ["date"].concat(hasWeather ? ["weather"] : [], keys, hasTrack ? ["track"] : [])
    property string current: "date"
    readonly property bool activity: keys.includes(current)
    onKeysChanged: {
        if (!keys.length) selected = "";
        else if (!cards.includes(selected)) selected = keys[0];
    }
    onRotationChanged: if (!rotation.includes(current)) current = keys[0] ?? "date"
    onDecisionChanged: if (decision && compact) {
        cancelTransition();
        selected = "assistant";
        current = selected;
    }
    onHasTrackChanged: if (compact && !keys.length && hasTrack) current = "track"
    onSelectedChanged: if (selected && (selected !== "weather" || hasWeather)) current = selected
    onCurrentChanged: {
        if (keys.includes(current)) selected = current;
        if (cycle?.running) cycle.restart();
    }
    onCompactChanged: {
        cancelTransition();
        if (!compact && current === "weather" && keys.length) selected = "weather";
        if (compact && selected) {
            if (selected === "weather" && !hasWeather) selected = keys[0] ?? "";
            current = selected || "date";
        }
    }
    readonly property Timer cycle: Timer {
        interval: 5000
        running: live.compact && live.rotation.length > 1
        repeat: true
        onTriggered: live.switchTo(live.rotation[(live.rotation.indexOf(live.current) + 1) % live.rotation.length])
    }
    property real reveal: 1
    property string pending: ""
    readonly property SequentialAnimation transition: SequentialAnimation {
        NumberAnimation { target: live; property: "reveal"; to: 0; duration: Tokens.fade * 0.55; easing.type: Easing.InQuad }
        ScriptAction { script: live.commitSelection() }
        NumberAnimation { target: live; property: "reveal"; to: 1; duration: Tokens.fade; easing.type: Easing.OutQuad }
    }
    function cancelTransition(): void {
        transition?.stop();
        pending = "";
        reveal = 1;
    }
    function commitSelection(): void {
        if (compact && rotation.includes(pending)) current = pending;
        else if (!compact && cards.includes(pending) && keys.length) selected = pending;
        pending = "";
    }
    function switchTo(key: string): void {
        if (pending) {
            pending = key;
            return;
        }
        if (key === (compact ? current : selected)) return;
        pending = key;
        if (Tokens.reducedMotion || !Tokens.fade) commitSelection();
        else transition.restart();
    }
    function advance(direction: int): void {
        const start = pending && cards.includes(pending) ? cards.indexOf(pending) : index;
        if (count > 1) switchTo(cards[(start + direction + count) % count]);
    }

    readonly property var step: selected === "update" ? update
        : task ? {current: task.percent, total: 100, percent: true} : null
    readonly property string stage: ({
        prepare: "Подготовка", auth: "Запрос прав", sync: "Синхронизация",
        download: "Загрузка", build: "Сборка AUR", install: "Установка", hooks: "Завершение"
    })[update?.phase] ?? "Обновление"
    readonly property string title: selected === "record" ? "Запись экрана"
        : selected === "update" ? "Обновление пакетов"
        : selected === "assistant" ? "OpenCode" : task?.notice?.summary || task?.sender || ""
    readonly property string detail: selected === "record" ? "Идёт запись"
        : selected === "update" ? stage + (update?.name ? " · " + update.name : "")
        : selected === "assistant" ? (decision ? "Нужно подтверждение" : "Выполняет задачу")
        : task?.sender || "Операция"
    readonly property string label: selected === "record" ? "Запись"
        : selected === "update" ? stage
        : selected === "assistant" && decision ? "Подтверждение" : title
    readonly property string value: selected === "record" ? recorder?.timerText ?? ""
        : !step?.total ? "" : step.current + (step.percent ? "%" : "/" + step.total)
    readonly property string icon: selected === "record" ? "record"
        : selected === "assistant" ? "code" : selected === "update" ? "reset" : "workspace"
}
