pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../ui/services"


ShellRoot {
    CaptureService {
        id: probe
        executable: Quickshell.env("HOSHIRA_CAPTURE_BIN")
        onFailed: console.error(status)
    }
    Window {
        title: "Test"
        visible: true
        width: 560
        height: 360
        color: "blue"
        Rectangle {
            color: "white"
            width: 120
            height: 120
            NumberAnimation on x { from: 0; to: 300; duration: 700; loops: Animation.Infinite }
        }
    }
    IpcHandler {
        target: "captureTest"
        function record(delay: int): void { probe.start(true, Quickshell.screens[0].name, false, delay); }
        function stop(): void { probe.stop(); }
        function busy(): bool { return probe.busy; }
        function active(): bool { return probe.recording; }
        function path(): string { return probe.savedPath; }
    }
}
