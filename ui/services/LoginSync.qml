pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import "../design"

Scope {
    id: sync
    required property CoreLink link
    required property string output
    property bool provisioned: false
    readonly property string source: link.wallpapers[output] ?? link.wallpapers["*"] ?? decodeURIComponent(Qt.resolvedUrl("../assets/dusk.png").toString().slice(7))
    readonly property string signature: provisioned && link.ready && link.executable && output
        ? JSON.stringify([link.executable, "login-sync", source, Tokens.accent.toString(), Tokens.tint.toString()]) : ""
    onSignatureChanged: if (signature) settle.restart()
    Process {
        running: true
        command: ["test", "-w", "/var/lib/hoshira-login/share"]
        onExited: code => sync.provisioned = code === 0
    }
    Timer {
        id: settle
        interval: 800
        onTriggered: {
            if (!sync.signature || writer.running) return;
            writer.sent = sync.signature;
            writer.command = JSON.parse(writer.sent);
            writer.running = true;
        }
    }
    Process {
        id: writer
        property string sent
        stdout: StdioCollector {}
        onExited: code => {
            if (code !== 0) console.warn(Tr.t("loginSync.failedRefreshBackgroundSddm"));
            if (sent !== sync.signature && sync.signature) settle.restart();
        }
    }
}
