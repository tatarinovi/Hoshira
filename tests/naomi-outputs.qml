pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "layout"
import "services"

ShellRoot {
    CoreLink { id: core }
    NaomiOverlay {
        id: overlay
        link: core
        preferences: core.preferences
    }
    TestCase {
        id: probe
        when: false
        property var grip
        property point end
        function cross(name, fraction) {
            const next = Quickshell.screens.find(s => s.name === name);
            const home = overlay.output;
            grip = findChild(overlay.contentItem, "naomi-carry");
            if (!next || !home || !grip.enabled || grip.busy) return false;
            mousePress(grip, grip.width / 2, grip.height * .2);
            const dx = next.x - home.x, dy = next.y - home.y;
            const x = Math.round(next.width * fraction), y = Math.round(next.height * .46);
            end = Qt.point(dx + x - grip.grabOrigin.x, dy + y - grip.grabOrigin.y);
            for (let i = 12; i >= 0; --i)
                mouseMove(grip, end.x - i*6, end.y + i*2, 3, Qt.LeftButton);
            wait(470);
            const settled = overlay.figure;
            wait(80);
            return overlay.color.a === 0 && overlay.figure === settled
                && (!overlay.animate || Math.abs(grip.figureY + overlay.figureHeight * grip.gripHeight - y) < 2)
                && grip.pressed && grip.dragging && !overlay.petting && overlay.output === home
                && overlay.visual === next && Math.abs(grip.target.x - x) < 2 && Math.abs(grip.target.y - y) < 2
                && (!overlay.animate || Math.abs(grip.figureX + overlay.figureWidth / 2 - x) < 2);
        }
    }
    IpcHandler {
        target: "transfer"
        function cross(name: string, left: bool): bool { return probe.cross(name, left ? .24 : .76); }
        function release(cancel: bool): void {
            if (cancel) probe.grip.release(false);
            probe.mouseRelease(probe.grip, probe.end.x, probe.end.y);
        }
        function motion(enabled: bool): void { overlay.animate = enabled; }
        function status(): string {
            return JSON.stringify({home:overlay.pinned, visual:overlay.visual?.name,
                ready:overlay.entered, savedLeft:core.preferences.naomi_dock_left,
                three:overlay.threeD, busy:!!probe.grip?.busy, left:overlay.figure.x === 0,
                bottom:overlay.figure.y + overlay.figure.height === overlay.sh,
                screens:Quickshell.screens.map(s => [s.name,s.x,s.y,s.width,s.height])});
        }
    }
}
