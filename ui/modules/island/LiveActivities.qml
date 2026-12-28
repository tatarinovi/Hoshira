pragma ComponentBehavior: Bound
import QtQuick
import "../../services"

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
    readonly property bool answering: !quiet && !!assistant?.generating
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
    readonly property int count: keys.length
    property string selected: ""
    readonly property int index: keys.indexOf(selected)
    readonly property var task: selected.startsWith("task:")
        ? tasks.find(entry => "task:" + entry.key === selected) ?? null : null
    onKeysChanged: {
        if (!keys.includes(selected)) selected = keys[0] ?? "";
    }
    onDecisionChanged: if (decision && compact) selected = "assistant"
    onSelectedChanged: if (cycle?.running) cycle.restart()
    readonly property Timer cycle: Timer {
        interval: 5000
        running: live.compact && live.count > 1
        repeat: true
        onTriggered: live.advance(1)
    }
    function advance(direction: int): void {
        if (count > 1) selected = keys[(index + direction + count) % count];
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
