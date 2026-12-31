import QtQuick

// A fullscreen client may be translucent. Pause only when a requested frame
// stops getting swaps on this specific surface. No polling while covered.
QtObject {
    id: guard
    required property bool enabled
    required property var window
    property bool stalled: false
    function expectFrame(): void {
        if (enabled && window && !stalled && !deadline.running)
            deadline.start();
    }
    function resume(): void {
        deadline.stop();
        stalled = false;
    }
    onEnabledChanged: resume()
    onWindowChanged: resume()
    readonly property Timer deadline: Timer {
        interval: 350
        onTriggered: guard.stalled = guard.enabled
    }
    readonly property Connections frames: Connections {
        target: guard.enabled ? guard.window : null
        function onFrameSwapped(): void { guard.resume(); }
    }
}
