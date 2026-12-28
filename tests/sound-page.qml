import QtQuick
import QtTest
import Quickshell
import "modules"
import "services/audio"

ShellRoot {
    component Stream: QtObject {
        property bool ready: true
        property QtObject audio: QtObject { property real volume: 0.8 }
    }
    Stream { id: music }
    Stream { id: call }
    Stream { id: game }
    MicDucking {
        id: duck
        enabled: page.audio.coreLink.micDucking
        playback: [{key:"music",nodes:[music]}, {key:"call",nodes:[call]}]
        captures: []
    }
    Window {
        visible: true
        width: 360
        height: 600
        color: "#202835"
        SoundPage {
            id: page
            width: parent.width
            audio: QtObject {
                property QtObject coreLink: QtObject {
                    property bool micDucking: false
                    function setOption(key, state) {
                        if (key === "mic_ducking") micDucking = state;
                    }
                }
                property var audioDevices: [
                    {isSink:true, name:"Наушники", audio:{volume:0.3}},
                    {isSink:true, name:"Колонки", audio:{volume:0.5}},
                    {isSink:false, name:"USB", audio:{volume:0.6}},
                    {isSink:true, name:"HDMI", audio:{volume:0.7}},
                    {isSink:true, name:"Bluetooth", audio:{volume:0.8}}
                ]
                property var sink: audioDevices[0]
                property var microphone: audioDevices[2]
                property bool available: true
                property bool inputAvailable: true
                property bool inputMuted: false
                property bool muted: false
                property var playbackGroups: [{ name:"Музыка", icon:"" }]
                property bool silent: false
                property real volume: 0.1
                function groupVolume(group) { return volume; }
                function groupMuted(group) { return silent; }
                function toggleGroupMute(group) { silent = !silent; }
                function setGroupVolume(group, value) { volume = value; }
                function toggleInput() { inputMuted = !inputMuted; }
                function toggleMuted() { muted = !muted; }
                function selectDevice(node) { sink = node; }
            }
        }
        Timer {
            interval: 200
            running: true
            onTriggered: {
                try { test.exercise(); }
                catch (error) {
                    const view = test.findChild(page, "outputs");
                    console.error("SOUND_FAIL", error.stack, "expanded", page.expanded,
                                  "count", view?.count, "height", view?.height,
                                  "implicit", view?.implicitHeight, "content", view?.contentHeight,
                                  "second", view?.itemAtIndex(1)?.text);
                    Qt.exit(1);
                }
            }
        }
        TestCase {
            id: test
            when: false
            function control(item, name) {
                if (item.Accessible.name === name && item.visible && (item.clicked !== undefined || item.moved !== undefined))
                    return item;
                for (const child of item.children) {
                    const found = control(child, name);
                    if (found) return found;
                }
                return null;
            }
            function clickReady(get, label) {
                console.log("SOUND_CHECK", label);
                tryVerify(() => { const item = get(); return !!item && item.visible && item.enabled && item.width > 0 && item.height > 0; });
                wait(40);
                mouseClick(get());
            }
            function exercise() {
                tryVerify(() => page.Window.window.visible && page.width > 0 && page.height > 0);
                const chooser = findChild(page, "outputChooser");
                verify(!!chooser, "Output chooser exists");
                compare(chooser.Accessible.name, "Вывод · Наушники");
                clickReady(() => chooser, "open output chooser");
                tryCompare(page, "expanded", 0);
                const outputs = findChild(page, "outputs");
                verify(!!outputs, "Output list exists");
                console.log("SOUND_CHECK output list fully expanded");
                tryVerify(() => outputs.visible && outputs.count === 4 && outputs.contentHeight > 0
                          && outputs.height >= outputs.contentHeight - 1);
                tryVerify(() => outputs.itemAtIndex(1)?.text === "Колонки");
                clickReady(() => outputs.itemAtIndex(1), "select speakers");
                tryVerify(() => page.audio.sink.name === "Колонки" && page.expanded === -1);
                tryCompare(outputs, "implicitHeight", 0);
                tryVerify(() => outputs.height <= 1);
                clickReady(() => control(page, "Микрофон · Отключить"), "mute microphone");
                verify(page.audio.inputMuted && !page.audio.muted);
                console.log("SOUND_CHECK set mixer volume");
                tryVerify(() => { const s = control(page, "Музыка"); return !!s && s.width > 0 && s.height > 0; });
                const slider = control(page, "Музыка");
                wait(40);
                mouseClick(slider, slider.leftPadding + slider.availableWidth * 0.75, slider.height / 2);
                console.log("SOUND_VOLUME", page.audio.volume);
                verify(page.audio.volume > 0.65 && page.audio.volume < 0.85);
                clickReady(() => control(page, "Музыка · Отключить"), "mute mixer group");
                verify(page.audio.silent);
                page.audio.playbackGroups = [];
                console.log("SOUND_CHECK remove mixer group");
                tryVerify(() => !control(page, "Музыка · Включить"));
                const toggle = findChild(page,"micDuckingToggle");
                clickReady(() => toggle, "enable microphone ducking");
                verify(toggle.checkedState);
                duck.captures = [{key:"call"}];
                tryVerify(() => music.audio.volume < 0.8 && music.audio.volume > 0.36, 1000);
                tryVerify(() => Math.abs(music.audio.volume - 0.36) < 0.001, 1000);
                compare(call.audio.volume, 0.8);
                duck.playback = [...duck.playback, {key:"game",nodes:[game]}];
                duck.captures = [{key:"call"},{key:"recorder"}];
                tryVerify(() => Math.abs(game.audio.volume - 0.36) < 0.001, 1000);
                game.audio.volume = 0.55;
                duck.captures = [{key:"call"}];
                wait(80);
                verify(Math.abs(music.audio.volume - 0.36) < 0.001);
                duck.captures = [];
                tryVerify(() => music.audio.volume > 0.37 && music.audio.volume < 0.8, 1000);
                duck.captures = [{key:"call"}];
                tryVerify(() => Math.abs(music.audio.volume - 0.36) < 0.001, 1000);
                compare(game.audio.volume < 0.55, true);
                clickReady(() => toggle, "disable microphone ducking");
                tryVerify(() => music.audio.volume === 0.8 && game.audio.volume === 0.55, 1500);
                console.log("SOUND_PAGE_PASS");
                Qt.quit();
            }
        }
    }
}
