import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    signal openKeyboardSettings()
    signal openNetworkSettings()
    signal lockRequested()
    signal openSettings
    signal openTool(string name, string output)
    property var preferences: ({})
    readonly property IntegrationSync integrations: IntegrationSync { link: root }
    readonly property CalendarService calendar: CalendarService { link: root }
    readonly property UserAccount account: UserAccount {}
    function setOption(key: string, value: var): void {
        const patch = {};
        patch[key] = value;
        send({v: 1, op: "set", key: "preferences", value: patch});
    }
    signal ranked(var message)
    signal usageChanged
    property bool noticeIcons: false
    property bool performanceSupported: false
    property var samples: []
    signal historyReceived(var history)
    property string executable: ""
    property var fonts: ({})
    property int surfaceOpacity: 62
    property string panelStyle: "capsules"
    property bool quiet: false
    property int unreadCount: 0
    readonly property bool unread: unreadCount > 0
    property var notices: []
    property bool ready: false
    readonly property int requiredApi: 8
    property int coreApi: 0
    readonly property bool needsUpdate: ready && coreApi < requiredApi
    property bool showSeconds: false
    property var layouts: ({})
    property var wallpapers: ({})
    property int overviewBlur: 0
    property var desktop: null
    property string errorMessage: ""

    function focus(kind: string, id: string): void {
        if (ready && desktop)
            send({
                v: 1,
                op: "focus",
                kind: kind,
                id: id
            });
    }

    function send(message: var): void {
        socket.write(JSON.stringify(message) + "\n");
        socket.flush();
    }

    Timer {
        id: retry
        interval: 250
        onTriggered: {
            interval = Math.min(5000, interval * 2);
            socket.connected = true;
        }
    }

    Socket {
        id: socket
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/sorae.sock"
        Component.onCompleted: connected = true
        onError: {
            if (!connected)
                retry.restart();
        }
        onConnectionStateChanged: {
            root.ready = false;
            root.performanceSupported = false;
            root.samples = [];
            root.desktop = null;
            if (connected) {
                retry.stop();
                root.send({
                    v: 1,
                    op: "watch",
                    desktop: true,
                    launcher: true,
                    notifications: true
                });
            } else {
                retry.restart();
            }
        }
        parser: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                const message = JSON.parse(data);
                if (message.event === "snapshot") {
                    root.coreApi = message.ui_api ?? 0;
                    root.noticeIcons = message.notice_icons === true;
                    root.performanceSupported = message.performance_supported === true;
                }
                if (message.performance !== undefined) {
                    root.samples = message.performance;
                    return;
                }
                if (message.notifications !== undefined) {
                    root.notices = message.notifications;
                    root.unreadCount = message.unread_count ?? (message.unread ? 1 : 0);
                    if (message.event === "notifications")
                        return;
                }
                if (message.executable)
                    root.executable = message.executable;
                if (message.history !== undefined) {
                    root.historyReceived(message.history);
                    return;
                }
                if (message.rows !== undefined) {
                    root.ranked(message);
                    return;
                }
                if (message.event === "usage") {
                    root.usageChanged();
                    return;
                }
                if (message.v !== 1 || !message.ok) {
                    root.errorMessage = message.error?.code ?? "protocol";
                    return;
                }
                if (message.event === "desktop" || message.event === "snapshot")
                    root.desktop = message.desktop ?? null;
                if (message.event === "desktop")
                    return;
                root.errorMessage = "";
                if (message.event === "snapshot" || message.event === "changed") {
                    root.preferences = message.config.preferences ?? {};
                    root.fonts = message.config.fonts ?? {};
                    root.surfaceOpacity = message.config.surface_opacity ?? 62;
                    root.panelStyle = message.config.panel_style ?? "capsules";
                    root.quiet = message.config.do_not_disturb ?? false;
                    root.showSeconds = message.config.show_seconds;
                    root.layouts = message.config.layouts;
                    root.wallpapers = message.config.wallpapers ?? {};
                    root.overviewBlur = message.config.overview_blur ?? 0;
                    root.ready = true;
                    retry.interval = 250;
                }
            }
        }
    }
}
