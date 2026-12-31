import QtQuick
import Quickshell
import "design"

ShellRoot {
    QtObject {
        id: surface
        signal frameSwapped()
    }
    FrameGuard {
        id: guard
        window: surface
        enabled: true
    }
    Timer {
        property int step: 0
        interval: 100
        repeat: true
        running: true
        function check(ok: bool): void {
            if (!ok) throw new Error("unexpected surface state at " + step);
        }
        onTriggered: {
            ++step;
            if (step <= 6) {
                check(!guard.stalled);
                guard.expectFrame();
                surface.frameSwapped();
            } else if (step === 12) {
                // No frame requested on an idle surface.
                check(!guard.stalled);
                guard.expectFrame();
            } else if (step === 18) {
                check(guard.stalled);
                surface.frameSwapped();
                check(!guard.stalled);
                guard.expectFrame();
            } else if (step === 24) {
                check(guard.stalled);
                guard.enabled = false;
                check(!guard.stalled);
                guard.expectFrame();
            } else if (step === 30) {
                check(!guard.stalled);
                console.log("FRAME_GUARD_PASS");
                Qt.quit();
            }
        }
    }
}
