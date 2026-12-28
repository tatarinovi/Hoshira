pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

// Keep the device volume, microphone and the recording application's return audio intact.
Scope {
    id: service
    required property bool enabled
    required property var playback
    required property var captures
    readonly property var quietNodes: {
        const nodes = new Set();
        if (enabled && captures.length) {
            for (const group of playback) {
                if (!captures.some(capture => capture.key === group.key))
                    for (const node of group.nodes) nodes.add(node);
            }
        }
        return nodes;
    }

    // Variants keeps a controller alive by node identity when streams join or leave.
    Variants {
        model: service.playback.reduce((nodes, group) => nodes.concat(group.nodes), [])
        Scope {
            id: stream
            required property var modelData
            readonly property bool quiet: service.quietNodes.has(modelData)
            readonly property var audio: modelData?.ready ? modelData.audio : null
            readonly property real current: audio?.volume ?? -1
            property bool initialized: false
            property real original: -1
            property real expected: -1
            property real level: 0

            function sync(): void {
                if (!initialized || !audio) return;
                fade.stop();
                if (quiet && original < 0) {
                    original = current;
                    expected = current;
                }
                if (original < 0) return;
                fade.from = current;
                fade.to = quiet ? original * 0.45 : original;
                fade.duration = quiet ? 320 : 650;
                fade.start();
            }
            onQuietChanged: sync()
            Component.onCompleted: {
                initialized = true;
                sync();
            }
            onCurrentChanged: {
                // PipeWire may round a volume set by us. A different level belongs
                // to the user or app and supersedes our saved volume for this session.
                if (original >= 0 && Math.abs(current - expected) > 0.001) {
                    fade.stop();
                    original = -1;
                }
            }
            onLevelChanged: {
                if (!audio || original < 0) return;
                expected = level;
                audio.volume = level;
            }
            NumberAnimation {
                id: fade
                target: stream
                property: "level"
                easing.type: Easing.InOutSine
                onFinished: if (!stream.quiet) stream.original = -1
            }
            Component.onDestruction: {
                if (audio && original >= 0 && Math.abs(current - expected) <= 0.001)
                    audio.volume = original;
            }
        }
    }
}
