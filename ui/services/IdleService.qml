pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// One set of Wayland subscriptions for the whole seat. Never synthesize input.
Scope {
    id: idle
    required property CoreLink link
    required property KeepAwake awake
    required property bool secured
    readonly property int lockMinutes: link.preferences.idle_lock_minutes ?? 0
    readonly property int screenMinutes: link.preferences.idle_screen_minutes ?? 0
    readonly property int sleepMinutes: link.preferences.idle_sleep_minutes ?? 0

    // Focus and elapsed time belong to Core. Send only idle state and local UTC offset.
    readonly property bool tracking: link.ready && link.activityTracking
    readonly property IdleMonitor inactivity: IdleMonitor {
        enabled: idle.tracking
        timeout: 60
        respectInhibitors: false
    }
    readonly property bool counting: tracking && !secured && !inactivity.isIdle
    function syncActivity(): void {
        if (tracking)
            link.send({v:1,op:"activity_state",active:counting,offset:-new Date().getTimezoneOffset()});
    }
    onCountingChanged: Qt.callLater(syncActivity)
    onTrackingChanged: Qt.callLater(syncActivity)
    Timer {
        running: idle.counting
        repeat: true
        interval: 60000
        onTriggered: idle.syncActivity()
    }

    readonly property IdleMonitor lockMonitor: IdleMonitor {
        enabled: idle.lockMinutes > 0
        timeout: Math.max(1, idle.lockMinutes * 60)
        respectInhibitors: false
    }
    readonly property IdleMonitor screenMonitor: IdleMonitor {
        enabled: idle.screenMinutes > 0
        timeout: Math.max(1, idle.screenMinutes * 60)
        respectInhibitors: true
    }
    readonly property IdleMonitor sleepMonitor: IdleMonitor {
        enabled: idle.sleepMinutes > 0
        timeout: Math.max(1, idle.sleepMinutes * 60)
        respectInhibitors: true
    }

    // Keep the timers running during a pause. Re-evaluate when the pause ends.
    readonly property bool sleepDue: sleepMinutes > 0 && sleepMonitor.isIdle && !awake.active && !awake.busy
    readonly property bool lockDue: lockMinutes > 0 && (lockMonitor.isIdle || sleepDue)
    readonly property bool screenDue: screenMinutes > 0 && screenMonitor.isIdle && !(awake.active && awake.keepScreen)
    property bool lockRequested: false
    property bool sleepSent: false
    property bool screenOff: false
    // A lost reply can mean the monitor switched off just before disconnect.
    // Repeat the current target after reconnect, but not on every idle tick.
    property var pendingOff: null
    property var failedOff: null
    property bool powerUnknown: false
    onLockDueChanged: {
        if (!lockDue) lockRequested = false;
        Qt.callLater(reconcile);
    }
    onSleepDueChanged: {
        if (!sleepDue) sleepSent = false;
        Qt.callLater(reconcile);
    }
    onSecuredChanged: Qt.callLater(reconcile)
    onScreenDueChanged: {
        failedOff = null;
        Qt.callLater(reconcile);
    }
    Component.onCompleted: Qt.callLater(reconcile)
    Connections {
        target: idle.link
        function onReadyChanged(): void {
            if (!idle.link.ready) {
                if (idle.pendingOff !== null) idle.powerUnknown = true;
                idle.pendingOff = null;
                idle.failedOff = null;
            } else if (idle.link.umbriel) Qt.callLater(idle.reconcile);
        }
        function onMonitorPowerResult(requestedOn: var): void {
            if (idle.pendingOff === null) return;
            idle.powerUnknown = requestedOn !== !idle.pendingOff;
            if (idle.powerUnknown) {
                idle.failedOff = idle.pendingOff;
                idle.link.idleIssue = Tr.t("idleService.failedEditPowerScreensUmbriel");
            } else {
                idle.screenOff = idle.pendingOff;
                idle.failedOff = null;
                idle.link.idleIssue = "";
            }
            idle.pendingOff = null;
            Qt.callLater(idle.reconcile);
        }
    }

    function reconcile(): void {
        if (lockDue && !secured && !lockRequested) {
            lockRequested = true;
            link.lockRequested();
        }
        // A screen switch may still be in flight when input resumes.
        if (link.umbriel) {
            if (link.ready && !link.needsUpdate && pendingOff === null && failedOff !== screenDue
                && (powerUnknown || screenOff !== screenDue)) {
                pendingOff = screenDue;
                link.send({v:1, op:"power_monitors", on:!screenDue});
            }
        } else if (!display.running && screenOff !== screenDue) {
            screenOff = screenDue;
            display.command = ["niri", "msg", "action", screenOff ? "power-off-monitors" : "power-on-monitors"];
            display.running = true;
        }
        if (sleepDue && !sleepSent && !suspend.running && (!lockDue || secured)) {
            sleepSent = true;
            suspend.running = true;
        }
    }
    Process {
        id: display
        onExited: code => {
            if (code) idle.link.idleIssue = Tr.t("idleService.failedEditPowerScreensNiri");
            else idle.link.idleIssue = "";
            if (idle.screenOff !== idle.screenDue) Qt.callLater(idle.reconcile);
        }
    }
    Process {
        id: suspend
        command: ["systemctl", "--no-ask-password", "suspend"]
        onExited: code => {
            idle.link.idleIssue = code ? Tr.t("idleService.failedGoSleepCheckPermissions") : "";
        }
    }
}
