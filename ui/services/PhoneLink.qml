pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// One event stream across settings, the control center and all active widget boards.
Scope {
    id: service
    required property string executable
    property var devices: []
    property bool restricted: false
    property bool online: false
    property bool failed: false
    property string pending: ""
    readonly property bool busy: !!pending || send.running
    property int clients: 0
    function acquire(): void {
        ++clients;
        attach();
    }
    function release(): void {
        --clients;
        Qt.callLater(stopIfUnused);
    }
    function stopIfUnused(): void {
        if (!clients && watch.running) watch.running = false;
    }
    function attach(): void {
        if (clients && !watch.running && executable) watch.running = true;
    }
    function act(command: string, options: var): void {
        if (!online || !restricted || busy) return;
        failed = false;
        pending = JSON.stringify(Object.assign({cmd: command}, options));
        send.running = true;
    }
    onExecutableChanged: Qt.callLater(attach)
    Process {
        id: watch
        command: [service.executable, "__phone", "watch"]
        stdout: SplitParser {
            onRead: data => {
                const message = JSON.parse(data);
                service.devices = message.devices;
                service.restricted = message.restricted;
                service.online = true;
            }
        }
        onExited: {
            service.online = false;
            service.devices = [];
            service.restricted = false;
        }
    }
    Process {
        id: send
        command: [service.executable, "__phone", "action"]
        stdinEnabled: true
        onStarted: {
            write(service.pending + "\n");
            service.pending = "";
        }
        onExited: code => {
            service.pending = "";
            service.failed = code !== 0;
        }
    }
}
