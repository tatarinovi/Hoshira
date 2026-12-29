pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "layout"

ShellRoot {
    NaomiOverlay {
        id: surface
        preferences: ({naomi_enabled: false})
        animate: false
    }
    IpcHandler {
        target: "probe"
        function selectOutput(output: string): void {
            surface.preferences = {naomi_enabled: output !== "off", naomi_output: output};
        }
        function pause(value: bool): void { surface.paused = value; }
        function animate(value: bool): void { surface.animate = value; }
        function state(): string {
            const actor = surface.actor;
            return JSON.stringify({
                visible: surface.visible, ready: !!actor?.ready, here: !!actor?.cursorHere,
                x: actor?.cursor.x, y: actor?.cursor.y, w: actor?.width, h: actor?.height,
                inside: !!actor?.stroke.inside, intensity: actor?.stroke.intensity,
                sw: surface.sw, sh: surface.sh,
                narrowMask: surface.mask.regions.length > 0 && surface.mask.regions.every(
                    r => r.width > 0 && r.x >= surface.padding && r.width < surface.figureWidth / 2)
            });
        }
        function close(): void { Qt.quit(); }
    }
}
