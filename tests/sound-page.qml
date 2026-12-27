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
                    {isSink:false, name:"USB", audio:{volume:0.6}}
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
        Timer { interval: 200; running: true; onTriggered: test.exercise() }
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
            function exercise() {
                mouseClick(control(page, "Вывод · Наушники"));
                tryVerify(() => !!control(page, "Колонки")?.width);
                const outputs = findChild(page, "outputs");
                tryVerify(() => outputs.height >= outputs.contentHeight);
                mouseClick(control(page, "Колонки"));
                tryVerify(() => page.audio.sink.name === "Колонки" && page.expanded === -1);
                tryCompare(outputs, "implicitHeight", 0);
                mouseClick(control(page, "Микрофон · Отключить"));
                verify(page.audio.inputMuted && !page.audio.muted);
                const slider = control(page, "Музыка");
                mouseClick(slider, slider.width * 0.75, slider.height / 2);
                verify(page.audio.volume > 0.65 && page.audio.volume < 0.85);
                mouseClick(control(page, "Музыка · Отключить"));
                verify(page.audio.silent);
                page.audio.playbackGroups = [];
                tryVerify(() => !control(page, "Музыка · Включить"));
                console.log("SOUND_PAGE_PASS");
                Qt.quit();
            }
        }
    }
}
