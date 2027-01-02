pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../design"
import "../modules/desktop"

// One reusable clip per card, in output-local logical coordinates. Moving a
// card updates its rectangle without rebuilding the list on every pointer event.
Region {
    id: clip
    required property WidgetBoard board
    readonly property var faces: Tokens.liquidGlass && board
        ? board.children.filter(child => child instanceof WidgetFace) : []
    readonly property Component part: Component {
        Region {
            required property int slot
            readonly property WidgetFace face: clip.faces[slot] ?? null
            readonly property bool painted: !!face?.visible && face.liquidPlate
            x: painted ? Math.round(clip.board.x + face.x) : 0
            y: painted ? Math.round(clip.board.y + face.y) : 0
            width: painted ? Math.round(face.width) : 0
            height: painted ? Math.round(face.height) : 0
            radius: painted ? Math.round(face.radius) : 0
        }
    }
    function ensureRegions(): void {
        for (let i = regions.length; i < faces.length; ++i)
            regions.push(part.createObject(clip, {slot:i}));
    }
    onFacesChanged: if (part) ensureRegions()
    Component.onCompleted: ensureRegions()
}
