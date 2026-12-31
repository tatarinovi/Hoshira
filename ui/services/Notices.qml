pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Scope {
    id: root
    required property CoreLink link
    property bool own: false
    property var live: ({})
    property bool islandAvailable: false
    readonly property bool canShowProgress: islandAvailable && link.ready && !link.needsUpdate
        && !link.errorMessage && !quiet && !link.preferences.island?.hidden?.includes("tasks")
    readonly property KittyFinish kitty: KittyFinish {
        enabled: root.canShowProgress && root.link.preferences.integrations?.fish === true
    }
    readonly property bool concealed: link.conceals("notifications", bannerOutput)
    onConcealedChanged: if (concealed) clearBanners()
    readonly property var tasks: canShowProgress
        ? Object.values(live).filter(entry => entry.hasProgress
            && link.preferences.notice_rules?.[entry.sender]?.progress !== false).reverse() : []
    function stackTag(n: Notification): string {
        const tag = n.hints["x-dunst-stack-tag"] || n.hints["x-canonical-private-synchronous"] || n.hints.synchronous;
        return typeof tag === "string" ? tag : "";
    }
    function percentage(n: Notification): int {
        const value = n.hints.value;
        if (!Number.isInteger(value) || value < 0 || value > 100 || n.urgency === NotificationUrgency.Critical)
            return -1;
        const osd = /volume|brightness|backlight|audio-volume|громкост|яркост/i;
        if (osd.test([n.hints.category, stackTag(n), n.summary, n.appName].join(" ")))
            return -1;
        return value;
    }
    // Only the visible cards live here. Native actions and expiry stay in live.
    property var banners: []
    readonly property string banner: banners[0]?.summary ?? ""
    property var openOutputs: []
    readonly property bool centerVisible: openOutputs.length > 0
    property string epoch: Date.now().toString(36) + "-" + Math.random().toString(36).slice(2)
    signal openCenter(string screen)
    // Query the bus itself, without activating an installed daemon.
    Process {
        id: probe
        command: ["busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameHasOwner", "s", "org.freedesktop.Notifications"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "b false") root.own = true;
                else if (text.trim() === "b true") owner.running = true;
            }
        }
    }
    // Quickshell retains its bus name across QML reloads. A different
    // process (even another Quickshell instance) must keep its own service.
    Process {
        id: owner
        command: ["busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "GetConnectionUnixProcessID", "s", "org.freedesktop.Notifications"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() === "u " + Quickshell.processId)
                root.own = true
        }
    }
    Timer {
        interval: 250
        running: true
        onTriggered: probe.running = true
    }
    Loader {
        active: root.own
        sourceComponent: NotificationServer {
            keepOnReload: false
            bodySupported: true
            actionsSupported: true
            bodyMarkupSupported: false
            onNotification: n => root.receive(n)
        }
    }
    readonly property bool temporary: link.quietUntil > 0
    readonly property string quietEnd: temporary
        ? Qt.formatDateTime(new Date(link.quietUntil), "dd.MM · HH:mm") : ""
    readonly property bool quiet: link.quiet || scheduled || temporary
    function toggleQuiet(): void {
        if (temporary) link.temporaryQuiet("off");
        else link.send({v:1, op:"set", key:"do_not_disturb", value:!link.quiet});
    }
    readonly property bool scheduled: {
        const p = link.preferences;
        if (!p.quiet_schedule || !scheduleClock.item) return false;
        const now = scheduleClock.item.date;
        const minute = now.getHours() * 60 + now.getMinutes();
        return p.quiet_start < p.quiet_end ? minute >= p.quiet_start && minute < p.quiet_end
                                          : minute >= p.quiet_start || minute < p.quiet_end;
    }
    Loader {
        id: scheduleClock
        active: !!root.link.preferences.quiet_schedule
        sourceComponent: SystemClock {precision: SystemClock.Minutes}
    }
    Process {
        id: chime
        command: ["canberra-gtk-play","-i","message-new-instant"]
    }
    onQuietChanged: if (quiet) clearBanners()
    property string bannerOutput: ""
    readonly property bool gameSuppressBanners: link.gameQuiet && link.gameOn(bannerOutput)
    onGameSuppressBannersChanged: {
        if (!gameSuppressBanners) return;
        for (const card of banners)
            if (!card.critical) hideBanner(card.key);
    }

    function setCenterVisible(output: string, visible: bool): void {
        if (openOutputs.includes(output) === visible) return;
        openOutputs = visible ? openOutputs.concat([output]) : openOutputs.filter(name => name !== output);
        if (visible) clearBanners();
    }
    function setBannerPaused(key: string, paused: bool): void {
        const card = banners.find(item => item.key === key);
        if (!card) return;
        if (card.reminderTimer) card.reminderTimer.paused = paused;
        else if (live[key]) live[key].paused = paused;
    }
    function hideBanner(key: string): void {
        const card = banners.find(item => item.key === key);
        if (!card) return;
        stopCard(card);
        banners = banners.filter(item => item.key !== key);
    }
    function stopCard(card: var): void {
        if (card.reminderTimer) {
            card.reminderTimer.stop();
            card.reminderTimer.destroy();
        } else {
            live[card.key]?.hide();
        }
    }
    function clearBanners(): void {
        for (const card of banners) stopCard(card);
        banners = [];
    }
    function present(card: var): void {
        const stack = banners.filter(item => item.key !== card.key);
        if (stack.length === 3) stopCard(stack.pop());
        const timer = card.reminderTimer ?? live[card.key].display;
        timer.reset((link.preferences.banner_seconds ?? 5) * 1000);
        banners = [card].concat(stack);
    }
    // Claim overdue reminders once, after receiving the current privacy and game state.
    readonly property bool pendingReminders: own && link.ready && !link.needsUpdate
        && (link.backendName !== "niri" || link.desktop?.casts_ready === true)
        && link.notices.some(item => item.reminder_pending)
    onPendingRemindersChanged: if (pendingReminders)
        link.send({v:1, op:"take_notification_reminders"})
    Connections {
        target: root.link
        function onSnoozedChanged() {
            // Close the live D-Bus object only after the Core acknowledged snoozing it.
            for (const item of root.link.snoozed)
                root.live[item.key]?.notice.dismiss();
        }
        function onNoticesChanged() {
            for (const card of root.banners) {
                if (card.reminderTimer && !root.link.notices.some(item => item.key === card.key))
                    root.hideBanner(card.key);
            }
        }
        function onRemindersReceived(keys: var) {
            for (const key of keys.slice().reverse()) {
                const item = root.link.notices.find(n => n.key === key);
                if (item) root.remind(item);
            }
        }
    }
    property Component reminderLifetime: Component {
        Deadline {
            required property string key
            paused: false
            onTriggered: root.hideBanner(key)
        }
    }
    function remind(item: var): void {
        const rule = link.preferences.notice_rules?.[item.app];
        if (!own || live[item.key] || quiet || rule?.history === false) return;
        if (!link.conceals("notifications", "") && !link.gameMute && link.preferences.notice_sound
                && rule?.sound !== false && !chime.running)
            chime.running = true;
        if (concealed || gameSuppressBanners || centerVisible || rule?.banner === false) return;
        const timer = reminderLifetime.createObject(root, {key:item.key});
        present({key:item.key, app:item.app, icon:item.icon, image:"", desktopEntry:"",
                    summary:item.summary || item.app, body:item.body, critical:false, reminderTimer:timer});
    }
    function receive(n: Notification): void {
        n.tracked = true;
        let key = epoch + "-" + n.id;
        const tag = stackTag(n);
        // Some senders use a stack tag with a fresh ID for every update.
        // Never allow one application to replace another sender's operation.
        const previous = tag && Object.values(live).find(item => item.tag === tag
            && item.notice.appName === n.appName && item.notice.desktopEntry === n.desktopEntry
            && item.percent >= 0 && item.notice !== n);
        const signature = previous?.lastProgress ?? "";
        if (previous) {
            key = previous.key;
            previous.notice.expire();
        }
        if (!live[key]) {
            const entry = lifetime.createObject(root, {key, notice: n, lastProgress: signature});
            const copy = Object.assign({}, live);
            copy[key] = entry;
            live = copy;
            // Replacements update the tracked object in-place. Coalesce fields
            // from the same D-Bus delivery before replacing the card and history.
            for (const signal of [n.summaryChanged, n.bodyChanged, n.appNameChanged,
                     n.appIconChanged, n.imageChanged, n.desktopEntryChanged, n.actionsChanged,
                     n.expireTimeoutChanged, n.hintsChanged, n.transientChanged, n.urgencyChanged])
                signal.connect(entry.scheduleUpdate);
            n.closed.connect(() => {
                if (root.live[key] !== entry) return;
                root.hideBanner(key);
                const next = Object.assign({}, root.live);
                delete next[key];
                root.live = next;
                entry.destroy();
            });
        }
        publish(key, n, !previous);
    }
    function historyIcon(n: Notification): string {
        const name = (n.appIcon || "").replace(/^image:\/\/icon\//, "");
        if (name && !name.includes("/") && Quickshell.iconPath(name, true)) return name;
        const id = n.desktopEntry || n.appName;
        return id && DesktopEntries.applications.values.length
            ? DesktopEntries.heuristicLookup(id)?.icon || id : id || "";
    }
    function publish(key: string, n: Notification, initial: bool): void {
        const entry = live[key];
        if (!entry || entry.notice !== n) return;
        entry.received = Date.now();
        entry.expiry.reset(n.expireTimeout < 0 ? 8000 : n.expireTimeout);
        const app = n.appName.slice(0, 80) || Tr.t("common.app");
        const rule = link.preferences.notice_rules?.[app];
        entry.sender = app;
        entry.tag = stackTag(n);
        const value = percentage(n);
        entry.percent = value === 100 ? -1 : value;
        const inIsland = entry.percent >= 0 && canShowProgress && rule?.progress !== false;
        const critical = n.urgency === NotificationUrgency.Critical;
        const announce = !concealed && !quiet && (!gameSuppressBanners || critical);
        const audible = !link.conceals("notifications", "") && !quiet && (!link.gameMute || critical);
        if (!inIsland && initial && audible && link.preferences.notice_sound && rule?.sound !== false && !n.hints["suppress-sound"] && !chime.running)
            chime.running = true;
        if (!inIsland && announce && !centerVisible && rule?.banner !== false) {
            const card = {
                key, app, critical, summary: n.summary.slice(0, 200) || app,
                body: n.body.slice(0, 900), icon: n.appIcon, image: n.image,
                desktopEntry: n.desktopEntry
            };
            present(card);
        } else {
            hideBanner(key);
        }
        // The archive stores text, not the percentage. Avoid broadcasting the
        // entire history on each value-only change.
        const archive = link.ready && !n.transient && rule?.history !== false;
        const signature = archive && inIsland ? JSON.stringify([app, n.summary.slice(0, 200),
            n.body.slice(0, 900), n.appIcon, n.desktopEntry]) : "";
        if (signature && signature === entry.lastProgress) return;
        entry.lastProgress = signature;
        if (!archive && link.ready && !initial)
            link.send({v:1, op:"dismiss_notification", key});
        if (archive)
            link.send({
                v: 1,
                op: "notify",
                icon: link.noticeIcons ? historyIcon(n) : undefined,
                key,
                app,
                summary: n.summary.slice(0, 200),
                body: n.body.slice(0, 900)
            });
    }
    // Pause both deadlines during interaction, so an action remains callable
    // even if the sender requested a short timeout. Zero means no expiry.
    component Deadline: Timer {
        property double deadline: 0
        property int remaining: 0
        required property bool paused
        function reset(ms: int): void {
            stop();
            remaining = ms;
            if (!paused && remaining > 0) resume();
        }
        function resume(): void {
            interval = remaining;
            deadline = Date.now() + interval;
            start();
        }
        onPausedChanged: {
            if (paused && running) {
                stop();
                remaining = Math.max(1, deadline - Date.now());
            } else if (!paused && remaining > 0) {
                resume();
            }
        }
        onTriggered: remaining = 0
    }
    property Component lifetime: Component {
        QtObject {
            id: entry
            required property string key
            required property Notification notice
            property string lastProgress: ""
            property string sender: ""
            property string tag: ""
            property int percent: -1
            readonly property bool hasProgress: percent >= 0
            property double received: 0
            property bool paused: false
            readonly property Deadline expiry: Deadline {
                paused: entry.paused
                onTriggered: entry.notice.expire()
            }
            readonly property Deadline display: Deadline {
                paused: entry.paused
                onTriggered: root.hideBanner(entry.key)
            }
            function scheduleUpdate(): void {
                Qt.callLater(entry.updateCard);
            }
            function updateCard(): void {
                if (root.live[key] === entry)
                    root.publish(key, notice, false);
            }
            function hide(): void {
                display.reset(0);
                paused = false;
            }
        }
    }
    function markRead(output: string): void {
        if (link.conceals("notifications", output)) return;
        clearBanners();
        if (link.ready && link.unread)
            link.send({
                v: 1,
                op: "read_notifications"
            });
    }
    function snooze(key: string, delay: string): void {
        if (link.ready && !link.needsUpdate)
            link.send({v:1, op:"snooze_notification", key, delay});
    }
    function dismiss(key: string): void {
        hideBanner(key);
        live[key]?.notice.dismiss();
        if (link.ready)
            link.send({v: 1, op: "dismiss_notification", key});
    }
    function dismissGroup(entries: var): void {
        // Snapshot keys before live dismissals can destroy the group delegate.
        const keys = new Set(entries.map(n => n.key));
        const archived = link.notices.concat(link.snoozed).filter(n => keys.has(n.key)).map(n => n.key);
        for (const key of keys)
            live[key]?.notice.dismiss();
        // Keep every request below the 64 KiB IPC frame, even with escaped keys.
        if (!link.ready) return;
        let batch = [];
        let bytes = 0;
        for (const key of archived) {
            const bound = JSON.stringify(key).length * 3 + 1;
            if (bytes + bound > 64000) {
                link.send({v:1, op:"dismiss_notifications", keys:batch});
                batch = [];
                bytes = 0;
            }
            batch.push(key);
            bytes += bound;
        }
        if (batch.length) link.send({v:1, op:"dismiss_notifications", keys:batch});
    }
    function clear(): void {
        clearBanners();
        for (const entry of Object.values(live))
            entry.notice.dismiss();
        if (link.ready)
            link.send({
                v: 1,
                op: "clear_notifications"
            });
    }
    function invoke(key: string, action: var): void {
        const n = live[key]?.notice;
        if (!n)
            return;
        hideBanner(key);
        action.invoke();
        if (live[key] && !n.resident)
            n.dismiss();
    }
}
