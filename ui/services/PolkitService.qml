pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../modules"
import "../design"

// A single agent for the process. Keep registration independent of the output list.
Scope {
    id: service
    required property string displayName
    required property bool locked
    readonly property string systemBus: Quickshell.env("DBUS_SYSTEM_BUS_ADDRESS") || ""
    readonly property bool enabled: Quickshell.env("HOSHIRA_POLKIT") !== "0"
        && (!systemBus || /^unix:path=\/(var\/)?run\/dbus\/system_bus_socket(,|$)/.test(systemBus))
    Loader {
        id: backend
        active: service.enabled
        source: "PolkitBackend.qml"
    }
    readonly property var listener: backend.item
    IpcHandler {
        target: "polkit"
        function registered(): bool { return service.registered; }
    }
    readonly property bool registered: !!listener?.isRegistered
    readonly property var request: registered ? listener?.flow : null
    readonly property bool pending: !!request && !request.isCompleted && !request.isCancelled
    // Pin the prompt to the output focused when the request arrived.
    property string output: ""
    onRequestChanged: output = request ? displayName : ""
    readonly property var display: Quickshell.screens.find(s => s.name === output) ?? Quickshell.screens[0] ?? null
    readonly property bool blocked: pending && (locked || !display)
    onBlockedChanged: if (blocked) Qt.callLater(cancelBlocked)
    function cancelBlocked(): void {
        if (blocked) request.cancelAuthenticationRequest();
    }
    Variants {
        model: service.pending && !service.blocked ? Quickshell.screens : []
        PanelWindow { // qmllint disable uncreatable-type
            id: overlay
            required property var modelData
            readonly property bool ownsPrompt: modelData === service.display
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "hoshira-polkit"
            WlrLayershell.keyboardFocus: ownsPrompt ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: Qt.alpha(Tokens.scrim, 0.18)
            // Keep the compositor effect and prompt on the same surface.
            BackgroundEffect.blurRegion: Region {
                width: overlay.width
                height: overlay.height
            }
            Loader {
                active: overlay.ownsPrompt
                anchors.centerIn: parent
                width: Math.min(470, Math.max(0, parent.width - 24))
                height: Math.min((item as Item)?.implicitHeight ?? 0, Math.max(0, parent.height - 24))
                sourceComponent: PolkitDialog {
                    request: service.blocked ? null : service.request
                }
            }
        }
    }
}
