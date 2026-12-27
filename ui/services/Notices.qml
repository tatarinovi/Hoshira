pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Scope {
    id: root
    required property CoreLink link
    property bool own: false
    property var live: ({})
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
    readonly property bool quiet: link.quiet || scheduled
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

    function setCenterVisible(output: string, visible: bool): void {
        if (openOutputs.includes(output) === visible) return;
        openOutputs = visible ? openOutputs.concat([output]) : openOutputs.filter(name => name !== output);
        if (visible) clearBanners();
    }
    function setBannerPaused(key: string, paused: bool): void {
        const entry = live[key];
        if (entry && banners.some(card => card.key === key))
            entry.paused = paused;
    }
    function hideBanner(key: string): void {
        if (!banners.some(card => card.key === key)) return;
        live[key]?.hide();
        banners = banners.filter(card => card.key !== key);
    }
    function clearBanners(): void {
        for (const card of banners)
            live[card.key]?.hide();
        banners = [];
    }
    function receive(n: Notification): void {
        n.tracked = true;
        const key = epoch + "-" + n.id;
        if (!live[key]) {
            const entry = lifetime.createObject(root, {key, notice: n});
            const copy = Object.assign({}, live);
            copy[key] = entry;
            live = copy;
            // Replacements update the tracked object in-place. Coalesce fields
            // from the same D-Bus delivery before replacing the card and history.
            for (const signal of [n.summaryChanged, n.bodyChanged, n.appNameChanged,
                     n.appIconChanged, n.imageChanged, n.desktopEntryChanged, n.actionsChanged,
                     n.expireTimeoutChanged, n.hintsChanged, n.transientChanged])
                signal.connect(entry.scheduleUpdate);
            n.closed.connect(() => {
                root.hideBanner(key);
                const next = Object.assign({}, root.live);
                delete next[key];
                root.live = next;
                entry.destroy();
            });
        }
        publish(key, n, true);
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
        const app = n.appName.slice(0, 80) || "Приложение";
        const rule = link.preferences.notice_rules?.[app];
        if (initial && !quiet && link.preferences.notice_sound && rule?.sound !== false && !n.hints["suppress-sound"] && !chime.running)
            chime.running = true;
        if (!quiet && !centerVisible && rule?.banner !== false) {
            const card = {
                key, app, summary: n.summary.slice(0, 200) || app,
                body: n.body.slice(0, 900), icon: n.appIcon, image: n.image,
                desktopEntry: n.desktopEntry
            };
            const stack = banners.filter(item => item.key !== key);
            if (stack.length === 3)
                live[stack.pop().key]?.hide();
            entry.display.reset((link.preferences.banner_seconds ?? 5) * 1000);
            banners = [card].concat(stack);
        } else {
            hideBanner(key);
        }
        if (link.ready && !n.transient && rule?.history !== false)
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
    function markRead(): void {
        clearBanners();
        if (link.ready && link.unread)
            link.send({
                v: 1,
                op: "read_notifications"
            });
    }
    function dismiss(key: string): void {
        live[key]?.notice.dismiss();
        if (link.ready)
            link.send({v: 1, op: "dismiss_notification", key});
    }
    function dismissGroup(entries: var): void {
        // Snapshot keys before live dismissals can destroy the group delegate.
        const keys = new Set(entries.map(n => n.key));
        const archived = link.notices.filter(n => keys.has(n.key)).map(n => n.key);
        for (const key of keys)
            live[key]?.notice.dismiss();
        if (link.ready && archived.length)
            link.send({v:1, op:"dismiss_notifications", keys:archived});
    }
    function clear(): void {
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
