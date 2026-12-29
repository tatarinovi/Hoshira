pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "services/audio"
import "design"
import "modules/desktop"

ShellRoot {
    Binding { target: AudioHistory; property: "executable"; value: Quickshell.env("HOSHIRA_TEST_BINARY") }
    Window {
        id: win
        property bool suspended: false
        width: 440
        height: 306
        color: "#161d2e"
        visible: true
        Column {
            id: samples
            x: 10
            y: 10
            spacing: 10
            Repeater {
                model: ["wave", "bars"]
                WidgetFace {
                    required property string modelData
                    width: 420; height: 138
                    spec: ({kind:"visualizer",visualizer_style:modelData,opacity:80})
                    weather: ({})
                    clock: ({date:new Date()})
                    media: ({player:null,pauseVisualizers:win.suspended})
                }
            }
        }
    }
    IpcHandler {
        target: "levels"
        function game(motion: bool, visualizers: bool): void {
            Tokens.gamePauseMotion = motion;
            win.suspended = visualizers;
        }
        function hide(): void { samples.visible = false; }
        function shot(path:string): void {
            win.contentItem.grabToImage(result => result.saveToFile(path));
        }
        function reveal(): void { samples.visible = true; }
        function state():string {
            const spectrum = AudioHistory.visualizerSpectrum;
            const trace = AudioHistory.waveform;
            const peak = spectrum.indexOf(Math.max(...spectrum));
            const signal = spectrum.length === 128 && peak >= 50 && peak <= 56
                && trace.length === 128 && trace.some(x=>x>0) && trace.some(x=>x<0);
            return [AudioHistory.viewers,!!AudioHistory.sink,AudioHistory.listening,
                AudioHistory.available,signal].join(":");
        }
    }
}
