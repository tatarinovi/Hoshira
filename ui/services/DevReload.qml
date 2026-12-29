import QtQuick
import Quickshell
import Quickshell.Io

IpcHandler {
    target: "hoshiraDev"
    enabled: Quickshell.env("HOSHIRA_DEV_RELOAD") === "1"

    function reload(): string {
        Qt.callLater(() => Quickshell.reload(false));
        return "requested";
    }
}
