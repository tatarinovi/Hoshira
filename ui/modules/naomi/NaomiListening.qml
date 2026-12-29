pragma ComponentBehavior: Bound
import QtQuick

// Keep the pose during short playback gaps, independently of the animation
// clock. In reduced motion only this one-shot timer is needed.
Timer {
    required property bool active
    required property bool playing
    property bool listening: false
    interval: 1800
    function sync(): void {
        if (active && listening && !playing) {
            restart();
            return;
        }
        stop();
        listening = active && playing;
    }
    Component.onCompleted: sync()
    onActiveChanged: sync()
    onPlayingChanged: sync()
    onTriggered: listening = false
}
