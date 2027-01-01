pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Subscribe only for the lifetime of a visible phone page or control center. No daemon activation or polling.
Scope {
    id: service
    required property string executable
    property var devices: []
    property bool restricted: false
    property bool online: false
    property bool failed: false
    property string pending: ""
    readonly property bool busy: !!pending || send.running
    function attach(): void {
        if (!watch.running && executable) watch.running = true;
    }
    function act(command: string, options: var): void {
        if (!online || !restricted || busy) return;
        failed = false;
        pending = JSON.stringify(Object.assign({cmd: command}, options));
        send.running = true;
    }
    Component.onCompleted: attach()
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
