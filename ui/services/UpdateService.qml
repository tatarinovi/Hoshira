pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// Shared across settings windows. Rust owns the cache and enforces the TTL.
Scope {
    id: service
    required property var link
    readonly property int hours: link.preferences.update_interval_hours ?? 0
    readonly property bool aur: link.preferences.update_aur === true
    readonly property bool enabled: !!link.executable && link.ready && !link.needsUpdate
    readonly property string schedule: enabled && hours ? hours + "/" + aur : ""
    property var sources: ({})
    property string issue: ""
    property string note: ""
    property string operation: ""
    property var progress: null
    readonly property bool busy: !!operation || installer.running || !!progress
    readonly property string subtitle: {
        if (installer.running) return Tr.t("updateService.updating");
        if (operation === "status") return Tr.t("updateService.readingCache");
        if (operation) return Tr.t("updateService.checkingUpdates");
        const times = [sources.hoshira, sources.pacman, aur ? sources.aur : null].map(s => s?.attempted_at || 0);
        const last = Math.max(...times);
        return last ? Tr.t("updateService.check") + Qt.formatDateTime(new Date(last * 1000), "dd.MM.yyyy HH:mm")
                    : Tr.t("updateService.checks");
    }
    property bool queued: false
    onScheduleChanged: {
        wake.stop();
        queued = false;
        wake.interval = 1500;
        if (schedule) wake.restart();
    }
    Timer {
        id: wake
        interval: 1500
        onTriggered: if (service.schedule) {
            if (service.busy) service.queued = true;
            else service.request("due");
        }
    }
    onBusyChanged: if (!busy && schedule && queued) {
        queued = false;
        Qt.callLater(request, "due");
    }
    function plan(): void {
        if (!schedule || wake.running || queued) return;
        const period = hours * 3600000;
        let delay = period;
        if (!issue) {
            for (const key of aur ? ["hoshira","pacman","aur"] : ["hoshira","pacman"]) {
                const latest = sources[key]?.attempted_at;
                if (latest) delay = Math.min(delay, latest * 1000 + period - Date.now());
            }
        }
        wake.interval = Math.max(60000, delay + 1000);
        wake.restart();
    }
    function inspect(): void { request("status"); }
    function check(): void { if (!busy) note = ""; request("check"); }
    function request(action: string): void {
        if (busy || !enabled || (action === "due" && !schedule)) return;
        const command = ["env",link.executable,"updates",action];
        if (action !== "check") command.push(String(hours));
        if (aur && action !== "status") command.push("all");
        issue = "";
        operation = action;
        task.command = command;
        task.running = true;
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => {
            try {
                const data = JSON.parse(reply.text);
                if (code || !data.ok || !["hoshira","pacman","aur"].every(key => Array.isArray(data.sources?.[key]?.items))) {
                    service.issue = data.error?.message || Tr.t("updateService.failedReadList");
                } else {
                    service.sources = data.sources;
                    if (service.operation !== "status" && Array.isArray(data.new_updates))
                        service.announce(data.new_updates);
                }
            } catch (_) {
                service.issue = Tr.t("updateService.errorCheckHoshira");
            }
            service.operation = "";
            service.plan();
        }
    }
    function announce(changed: var): void {
        if (!changed.some(key => available(key))) return;
        const parts = [];
        if (available("hoshira")) parts.push("Hoshira");
        if (available("pacman")) parts.push("Arch Linux · " + sources.pacman.items.length);
        if (available("aur")) parts.push("AUR · " + sources.aur.items.length);
        Quickshell.execDetached(["notify-send", "-a", "Hoshira", "-i", "system-software-update",
            Tr.t("updateService.available"), parts.join("   /   ")]);
    }
    function available(key: string): bool {
        return !issue && (key !== "aur" || aur) && sources[key]?.state === "available" && !sources[key].stale;
    }
    function canUpgrade(target: string): bool {
        if (!enabled || busy) return false;
        if (target === "hoshira") return available("hoshira");
        if (target === "system") return available("pacman");
        return target === "all" && available("aur") && (available("pacman") ||
            (sources.pacman?.state === "current" && !sources.pacman.stale));
    }
    // stderr also contains diagnostics from systemd and helpers. Display only
    // whitelisted progress events and never carry a counter over into a new phase.
    function readProgress(line: string): void {
        if (!progress || line.length > 4096) return;
        let event;
        try { event = JSON.parse(line); } catch (_) { return; }
        if (event?.event !== "progress" ||
                !["auth","sync","download","build","install","hooks","prepare"].includes(event.phase)) return;
        const counted = Number.isSafeInteger(event.current) && Number.isSafeInteger(event.total)
            && event.total > 0 && event.current >= 0 && event.current <= event.total;
        const name = typeof event.package === "string" && /^[a-zA-Z0-9_+@.:-]{1,200}$/.test(event.package)
            ? event.package : "";
        const percent = !counted && Number.isSafeInteger(event.percent) && event.percent >= 0 && event.percent <= 100;
        progress = {phase:event.phase, name:name, percent,
            current:counted ? event.current : percent ? event.percent : 0,
            total:counted ? event.total : percent ? 100 : 0};
    }
    function upgrade(target: string, allowAur = false): void {
        if (!canUpgrade(target) || (target === "all" && !allowAur)) return;
        const keys = target === "hoshira" ? ["hoshira"] : target === "all" ? ["pacman","aur"] : ["pacman"];
        if (keys.some(key => !sources[key]?.checked_at || Date.now() - sources[key].checked_at*1000 >= (hours || 6)*3600000)) {
            issue = Tr.t("updateService.staleData");
            return;
        }
        note = target === "hoshira" ? Tr.t("updateService.hoshiraInterface") : "";
        progress = target === "hoshira" ? null : {phase:"prepare", name:"", current:0, total:0};
        const args = ["env","systemd-run","--user","--wait","--pipe","--quiet","--collect",
            "--unit=hoshira-upgrade","--expand-environment=no","--",link.executable,"upgrade",target,"--gui"];
        if (target === "all") args.push("--allow-aur-builds");
        installer.command = args;
        installer.running = true;
    }
    Process {
        id: installer
        stdout: StdioCollector { id: result }
        stderr: SplitParser { onRead: data => service.readProgress(data) }
        onExited: code => {
            try {
                const info = JSON.parse(result.text);
                service.note = code || !info.ok ? info.error?.message || Tr.t("updateService.interrupted")
                    : info.changed === false ? Tr.t("updateService.hoshira") : Tr.t("updateService.complete");
            } catch (_) {
                service.note = Tr.t("updateService.failedGetCheckStateHoshira");
            }
            // A cancelled transaction may already have applied some packages.
            service.sources = {};
            service.progress = null;
            if (service.enabled) Qt.callLater(service.request, "check");
        }
    }
}
