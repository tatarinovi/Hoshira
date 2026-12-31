pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import "../../services"
import "../../design"
import "IslandCards.js" as Cards

// Selection belongs to this island. Timers, jobs and actions stay in their services.
QtObject {
    id: live
    required property CaptureService recorder
    required property AssistantService assistant
    required property var update
    required property var tasks
    property KittyFinish kitty: null
    required property bool quiet
    required property bool compact
    readonly property bool decision: !quiet && !!assistant?.needsDecision
    readonly property bool answering: !quiet && !!assistant?.showActivity && assistant.generating
    readonly property var settings: Tokens.prefs.island
    readonly property var keys: rotation.filter(key => !["date", "weather", "track"].includes(key))
    required property bool hasWeather
    required property bool hasTrack
    property string selected: ""
    readonly property var rotation: Cards.available(settings, {
        date: true, weather: hasWeather, track: hasTrack,
        record: recorder?.recording, update: !quiet && !!update, assistant: decision || answering,
        kitty: !quiet && !!kitty?.active,
        tasks: quiet ? [] : tasks
    })
    property string current: "date"
    readonly property bool activity: keys.includes(current)
    onKeysChanged: {
        if (!keys.length) selected = "";
        else if (selected !== "weather" && !keys.includes(selected)) selected = keys[0];
    }
    onRotationChanged: {
        if (!rotation.includes(current)) current = rotation[0] ?? "";
        if (selected === "weather" && !rotation.includes("weather")) selected = keys[0] ?? "";
    }
    readonly property bool showKitty: compact && !decision && keys.includes("kitty")
    onShowKittyChanged: if (showKitty) {
        cancelTransition();
        selected = current = "kitty";
    }
    onDecisionChanged: if (decision && compact) {
        cancelTransition();
        selected = "assistant";
        current = selected;
    }
    onHasTrackChanged: if (compact && !keys.length && hasTrack && !settings?.hidden?.includes("track")) current = "track"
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
            current = selected || rotation[0] || "";
        }
    }
    readonly property Timer cycle: Timer {
        interval: 1000 * (live.settings?.cycle_seconds ?? 5)
        running: live.compact && !live.showKitty && live.rotation.length > 1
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
        prepare: Tr.t("liveActivities.prepare"), auth: Tr.t("liveActivities.permissionRequest"), sync: Tr.t("liveActivities.sync"),
        download: Tr.t("liveActivities.loading"), build: Tr.t("liveActivities.aur"), install: Tr.t("liveActivities.install"), hooks: Tr.t("liveActivities.finishing")
    })[update?.phase] ?? Tr.t("liveActivities.update")

    // The compact slot and expanded tiles read the same service data independently.
    function describe(key: string): var {
        if (key === "kitty" && kitty) return {
            title: Tr.t("display.kitty"), icon: "code", value: kitty.elapsed, task: null, step: null,
            detail: kitty.code ? Tr.t("liveActivities.error") + kitty.code : Tr.t("liveActivities.command")
        };
        const entry = key.startsWith("task:") ? tasks.find(item => "task:" + item.key === key) ?? null : null;
        const progress = key === "update" ? update : entry ? {current: entry.percent, total: 100, percent: true} : null;
        return {
            task: entry,
            step: progress,
            title: key === "record" ? Tr.t("common.recordingScreen") : key === "update" ? Tr.t("common.packageUpdate")
                : key === "assistant" ? "OpenCode" : entry?.notice?.summary || entry?.sender || "",
            detail: key === "record" ? Tr.t("common.recordingActive")
                : key === "update" ? stage + (update?.name ? " · " + update.name : "")
                : key === "assistant" ? (decision ? Tr.t("liveActivities.needConfirm") : Tr.t("liveActivities.working"))
                : entry?.sender || Tr.t("liveActivities.operation"),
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
    readonly property string label: selected === "record" ? Tr.t("common.recording")
        : selected === "kitty" && kitty ? kitty.label
        : selected === "update" ? stage
        : selected === "assistant" && decision ? Tr.t("common.confirmation") : title
}
