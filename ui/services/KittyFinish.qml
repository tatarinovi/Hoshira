pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// One short-lived result shared by all islands. No command text or history.
Scope {
    id: result
    required property bool enabled
    property int code: 0
    property string elapsed: ""
    readonly property bool active: expiry.running
    readonly property string label: code ? Tr.t("kittyFinish.kittyError") : Tr.t("kittyFinish.kittyDone")
    function dismiss(): void { expiry.stop(); }
    onEnabledChanged: if (!enabled) dismiss()
    Timer { id: expiry; interval: 5000 }
    IpcHandler {
        target: "kitty"
        function finished(milliseconds: real, status: int): void {
            if (!result.enabled || !Number.isSafeInteger(milliseconds) || milliseconds <= 10000
                    || status < 0 || status > 255) return;
            const seconds = Math.floor(milliseconds / 1000);
            const hours = Math.floor(seconds / 3600);
            const pad = n => String(n).padStart(2, "0");
            result.code = status;
            result.elapsed = (hours ? hours + ":" : "") + pad(Math.floor(seconds / 60) % 60) + ":" + pad(seconds % 60);
            expiry.restart();
        }
    }
}
