pragma Singleton
import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire

// One FFT stream per shell. Exclude outgoing links to our own monitor.
QtObject {
    id: audio
    property int viewers: 0
    property bool suspended: false
    property string executable: ""
    readonly property var sink: viewers > 0 && Pipewire.ready ? Pipewire.defaultAudioSink : null
    readonly property PwNodeLinkTracker inputs: PwNodeLinkTracker { node: audio.sink }
    readonly property PwObjectTracker states: PwObjectTracker { objects: audio.inputs.linkGroups }
    readonly property bool listening: !!sink && inputs.linkGroups.some(link =>
        link.target === audio.sink && link.state === PwLinkState.Active)
    readonly property string target: listening && executable ? sink.name : ""
    readonly property bool available: !!frame
    readonly property real volume: frame?.volume ?? 0
    readonly property real energy: volume > 0 ? Math.sqrt(volume) : 0
    readonly property var visualizerSpectrum: frame?.spectrum ?? []
    readonly property var waveform: frame?.waveform ?? []
    property var frame: null
    property int failures: 0

    onTargetChanged: {
        launch.stop();
        frame = null;
        failures = 0;
        if (recorder.running) recorder.running = false;
        else if (target) launch.start();
    }

    readonly property Timer launch: Timer {
        interval: audio.failures ? Math.min(30000, 2000 * audio.failures) : 75
        onTriggered: {
            if (!audio.target || audio.recorder.running) return;
            audio.recorder.command = [audio.executable, "spectrum", audio.target];
            audio.recorder.running = true;
        }
    }
    readonly property Process recorder: Process {
        stdout: SplitParser {
            onRead: text => {
                if (!audio.target || audio.target !== audio.recorder.command[2]) return;
                try {
                    const data = JSON.parse(text);
                    if (data.spectrum?.length !== 128 || data.waveform?.length !== 128) return;
                    audio.failures = 0;
                    audio.frame = data;
                } catch (_) { audio.frame = null; }
            }
        }
        onExited: {
            audio.frame = null;
            if (audio.target) {
                if (audio.target === command[2]) audio.failures = Math.min(15, audio.failures + 1);
                audio.launch.restart();
            }
        }
    }
}
