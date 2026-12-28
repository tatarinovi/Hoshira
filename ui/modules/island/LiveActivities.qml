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
    property string selected: ""
    readonly property var rotation: ["date"].concat(hasWeather ? ["weather"] : [], keys, hasTrack ? ["track"] : [])
    property string current: "date"
    readonly property bool activity: keys.includes(current)
    onKeysChanged: {
        if (!keys.length) selected = "";
        else if (selected !== "weather" && !keys.includes(selected)) selected = keys[0];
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
        pending = "";
    }
    function switchTo(key: string): void {
        if (pending) {
            pending = key;
            return;
        }
        if (key === current) return;
        pending = key;
        if (Tokens.reducedMotion || !Tokens.fade) commitSelection();
        else transition.restart();
    }

    readonly property string stage: ({
        prepare: "Подготовка", auth: "Запрос прав", sync: "Синхронизация",
        download: "Загрузка", build: "Сборка AUR", install: "Установка", hooks: "Завершение"
    })[update?.phase] ?? "Обновление"

    // The compact slot and expanded tiles read the same service data independently.
    function describe(key: string): var {
        const entry = key.startsWith("task:") ? tasks.find(item => "task:" + item.key === key) ?? null : null;
        const progress = key === "update" ? update : entry ? {current: entry.percent, total: 100, percent: true} : null;
        return {
            task: entry,
            step: progress,
            title: key === "record" ? "Запись экрана" : key === "update" ? "Обновление пакетов"
                : key === "assistant" ? "OpenCode" : entry?.notice?.summary || entry?.sender || "",
            detail: key === "record" ? "Идёт запись"
                : key === "update" ? stage + (update?.name ? " · " + update.name : "")
                : key === "assistant" ? (decision ? "Нужно подтверждение" : "Выполняет задачу")
                : entry?.sender || "Операция",
            value: key === "record" ? recorder?.timerText ?? ""
                : !progress?.total ? "" : progress.current + (progress.percent ? "%" : "/" + progress.total),
            icon: key === "record" ? "record" : key === "assistant" ? "code" : key === "update" ? "reset" : "workspace"
        };
    }
    readonly property var info: describe(selected)
    readonly property var task: info.task
    readonly property var step: info.step
    readonly property string title: info.title
    readonly property string detail: info.detail
    readonly property string value: info.value
    readonly property string label: selected === "record" ? "Запись"
        : selected === "update" ? stage
        : selected === "assistant" && decision ? "Подтверждение" : title
}
