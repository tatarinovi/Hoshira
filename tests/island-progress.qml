import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "services"
import "modules/island"
import "design"

ShellRoot {
    CoreLink { id: core }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    Notices { id: inbox; link: core; islandAvailable: true }
    CaptureService { id: capture; executable: "" }
    WeatherService { id: weatherData; city: "" }
    FileShelf { id: files }
    Window {
        visible: true
        width: 740; height: 480
        DynamicIsland {
            id: island
            x: 25; y: 25
            notifications: inbox
            recorder: capture
            shelf: files
            weather: weatherData
            availableWidth: 680; availableHeight: 422; compactLimit: 352
            outputName: "TEST"
            atTop: true
            timeText: "10:30"
            now: new Date()
            online: core.ready
            errorMessage: ""
            searching: false
            launcher: null
            media: QtObject {
                signal beat(real strength)
                property real cpu: 0
                property var players: []
                property real position: 0
                property bool controlsVisible: false
                property bool playing: false
                property string currentLine: ""
                property real lineProgress: 0
                property bool monitoring: false
                property real energy: 0
            }
        }
        TestCase { id: test; when: false }
    }
    IpcHandler {
        target: "progress"
        function state(): string {
            return JSON.stringify({ready:core.ready && !core.needsUpdate && inbox.own, values:island.allowTasks ? inbox.tasks.map(t=>t.percent) : [], banner:inbox.banner,
                hidden: !!core.preferences.island?.hidden?.includes("tasks"),
                fish: !!core.preferences.integrations?.fish, kitty: inbox.kitty.active,
                phase: island.showingActivity ? test.findChild(island, "activityPhase")?.text : "",
                elapsed: island.showingActivity ? test.findChild(island, "activityValue")?.text : "",
                pane:island.pane, task:island.task?.percent ?? -1, count: Object.keys(inbox.live).length});
        }
        function share(enabled: bool): void {
            core.desktop = {active_casts: enabled ? 1 : 0, casts_ready:true};
        }
        function record(enabled: bool): void { capture.recording = enabled; }
        function open(): void { test.mouseClick(island,300,16); }
        function invoke(): bool {
            const rows = test.findChild(island, "islandTasks");
            function lookup(item) {
                if (item.text === "Stop" && item.click) return item;
                for (const child of item.children) {
                    const found = lookup(child);
                    if (found) return found;
                }
            }
            const result = rows && lookup(rows);
            if (!result?.enabled) return false;
            result.click();
            return true;
        }
    }
}
