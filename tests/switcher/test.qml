import QtQuick
import Quickshell
import Quickshell.Io
import "services"
import "layout"

ShellRoot {
    id: test
    property int reveals: 0

    CoreLink { id: core }
    WindowSwitcher {
        id: chooser
        link: core
        activeOutput: Quickshell.screens[0]?.name ?? ""
        blocked: false
        lib: Quickshell.env("SORAE_TEST_LIB")
        onRevealedChanged: if (revealed) test.reveals++
    }
    SwitcherOverlay { id: overlay; controller: chooser }
    function countFrames(item: Item): int {
        if (!item.visible) return 0;
        if (item instanceof Image && item.status === Image.Ready && String(item.source).startsWith("data:image/png;base64,"))
            return 1;
        return item.children.reduce((sum, child) => sum + countFrames(child), 0);
    }
    IpcHandler {
        target: "test"
        function order(): string { return chooser.available ? core.desktop.recent_windows.join(",") : ""; }
        function position(): int { return chooser.index; }
        function selected(): string { return chooser.selected; }
        function reveals(): int { return test.reveals; }
        function frames(): int { return overlay.visible ? test.countFrames(overlay.contentItem) : 0; }
    }
}
