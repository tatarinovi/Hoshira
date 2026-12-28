import QtQuick
import QtTest
import Quickshell
import "modules"

ShellRoot {
    Window {
        visible: true
        width: 360
        height: 600
        color: "#202835"
        SoundPage {
            id: page
            width: parent.width
            audio: QtObject {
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
                console.log("SOUND_PAGE_PASS");
                Qt.quit();
            }
        }
    }
}
