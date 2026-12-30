pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "services/audio"
import "design"
import "modules/desktop"
import "modules/desktop/vendor"

ShellRoot {
    id: fixture
    Binding { target: AudioHistory; property: "executable"; value: Quickshell.env("HOSHIRA_TEST_BINARY") }
    property int frames: 0
    property int dormantUpdates: 0
    property int thumbnails: 0
    Connections {
        target: AudioHistory
        function onFrameChanged() { if (AudioHistory.available) fixture.frames++; }
    }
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
                    outputName: "DP-1"
                    spec: ({kind:"visualizer",visualizer_style:modelData,opacity:80})
                    weather: ({})
                    clock: ({date:new Date()})
                    media: ({player:null,pauseVisualizers:win.suspended})
                }
            }
        }
    }
    Window {
        id: other
        width: 440
        height: 306
        WidgetBoard {
            anchors.fill: parent
            outputName: "DP-2"
            items: ["aura","line"].map(style => ({
                kind:"visualizer", visualizer_style:style, width:440, height:306, x:0, y:0, opacity:0
            }))
            weather: ({})
            clock: ({date:new Date()})
            media: ({player:null})
        }
    }
    Window {
        id: gallery
        width: 760
        height: 360
        Loader {
            active: gallery.visible
            anchors.fill: parent
            sourceComponent: VisualizerOptions {
                spec: ({visualizer_style:"wave"})
                screenWidth: win.width
                screenHeight: win.height
                indices: [0]
                selected: 0
            }
        }
    }
    function sources(item: Item, observe: bool): int {
        let count = 0;
        for (const child of item.children) {
            if (observe && child instanceof AudioVisualizer && child.preview)
                fixture.thumbnails++;
            if (child instanceof Motion || child instanceof AuraMotion) {
                count += Number(child.sourceAudio === AudioHistory);
                if (observe && child instanceof Motion && !child.active)
                    child.rawBandsChanged.connect(() => fixture.dormantUpdates++);
            } else {
                count += sources(child, observe);
            }
        }
        return count;
    }
    IpcHandler {
        target: "levels"
        function game(motion: bool, visualizers: bool): void {
            Tokens.gamePauseMotion = motion;
            win.suspended = visualizers;
        }
        function hide(): void { samples.visible = false; }
        function second(show: bool): void { other.visible = show; }
        function previews(show: bool): void { gallery.visible = show; }
        function sources(observe: bool): string {
            return [win, other, gallery].map(w => fixture.sources(w.contentItem, observe)).join(":");
        }
        function updates(): int { return fixture.dormantUpdates; }
        function thumbnails(): int { return fixture.thumbnails; }
        function frames(): int { return fixture.frames; }
        function suspend(value: bool): void { AudioHistory.suspended = value; }
        function close(): void { win.close(); }
        function finish(): void { Qt.callLater(Qt.quit); }
        function reopen(): void { win.show(); }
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
