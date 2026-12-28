pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

Scope {
    id: events
    required property var media
    required property string keyboard
    property string previous: ""
    signal changed(string kind, int level, bool muted)

    onKeyboardChanged: {
        if (keyboard && previous && keyboard !== previous) changed("keyboard", 0, false);
        previous = keyboard;
    }

    // Snapshot once per device. Coalesce simultaneous mute and level signals.
    component AudioLevel: QtObject {
        required property string kind
        required property var node
        readonly property var audio: node?.audio ?? null
        readonly property int level: Math.round((audio?.volume ?? 0) * 100)
        readonly property bool muted: !!audio?.muted
        property var source: null
        property int lastLevel: -1
        property bool lastMuted: false
        function update(): void {
            if (audio && source === audio && (lastLevel !== level || lastMuted !== muted))
                events.changed(kind, level, muted);
            source = audio;
            lastLevel = level;
            lastMuted = muted;
        }
        onAudioChanged: Qt.callLater(update)
        onLevelChanged: Qt.callLater(update)
        onMutedChanged: Qt.callLater(update)
        Component.onCompleted: Qt.callLater(update)
    }
    AudioLevel { kind: "sound"; node: events.media.available ? events.media.sink : null }
    AudioLevel { kind: "mic"; node: events.media.inputAvailable ? events.media.microphone : null }
}
