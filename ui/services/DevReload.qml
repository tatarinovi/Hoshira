import QtQuick
import Quickshell
import Quickshell.Io

IpcHandler {
    target: "soraeDev"
    enabled: Quickshell.env("SORAE_DEV_RELOAD") === "1"

    function reload(): string {
        Qt.callLater(() => Quickshell.reload(false));
        return "requested";
    }
}
