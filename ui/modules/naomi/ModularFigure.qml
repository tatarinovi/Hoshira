pragma ComponentBehavior: Bound
import QtQuick
import "../../assets/naomi/modular/RigData.js" as Rig

// One time source for every surface, even when the upper garment changes.
Item {
    id: figure
    property string upper: "top"
    property bool base: false
    property bool playing: true
    property point cursor: Qt.point(-1, -1)
    property bool cursorHere: false
    readonly property HeadStroke stroke: HeadStroke {}
    function feedCursor(): void {
        if (cursorHere && canvas.scale > 0)
            stroke.sample((cursor.x - canvas.x) / canvas.scale + 110,
                (cursor.y - canvas.y) / canvas.scale + 22);
        else stroke.leave();
    }
    onCursorChanged: if (cursorHere) feedCursor()
    onCursorHereChanged: feedCursor()
    onHeightChanged: stroke.leave()
    onWidthChanged: stroke.leave()
    function advance(dt: real): void {
        if (dt <= 0) return;
        phase = (phase + dt) % Rig.seconds;
        stroke.advance(dt);
    }
    property real phase: 0.63
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
    readonly property string garment: base ? "base" : upper === "tank" ? "tank" : "top"
    readonly property real position: ((phase % Rig.seconds) + Rig.seconds) % Rig.seconds
    readonly property real blink: {
        for (const [center, close, hold, open] of Rig.blinks) {
            const t = position - center;
            if (t < -close - hold / 2 || t > open + hold / 2) continue;
            const x = Math.min(1, t < 0 ? 1 + (t + hold / 2) / close : 1 - (t - hold / 2) / open);
            return x * x * (3 - 2 * x);
        }
        return 0;
    }
    readonly property bool ready: software ? fallback.status === Loader.Ready :
        atlas.status === Image.Ready && keys.status === Image.Ready
    readonly property url assets: Qt.resolvedUrl("../../assets/naomi/modular/")
    implicitHeight: 313
    implicitWidth: height * 420 / 1020

    FrameAnimation {
        running: figure.playing && figure.visible && figure.ready && !figure.software
        onTriggered: figure.advance(Math.min(frameTime, 0.08))
    }
    Loader {
        id: fallback
        active: figure.software
        anchors.fill: parent
        sourceComponent: NaomiLook {
            garment: figure.garment
        }
    }
    Image {
        id: atlas
        source: figure.software ? "" : figure.assets + "art.png"
        mipmap: true
        visible: false
    }
    Image {
        id: keys
        source: figure.software ? "" : figure.assets + "keys.png"
        smooth: false
        visible: false
    }
    Item {
        id: canvas
        width: 420
        height: 1020
        scale: Math.min(figure.width / width, figure.height / height)
        transformOrigin: Item.TopLeft
        x: (figure.width - width * scale) / 2
        y: figure.height - height * scale
        Repeater {
            model: figure.ready && !figure.software ? Rig.parts : []
            ShaderEffect {
                id: part
                required property var modelData
                readonly property string key: modelData.id
                objectName: "naomi-" + key
                visible: key === "feet" ? figure.base :
                    (key === "top" || key === "tank") ? figure.garment === key :
                    !modelData.wear || !figure.base
                x: modelData.x - 110
                y: modelData.y - 22
                width: modelData.w
                height: modelData.h
                mesh: GridMesh { resolution: Qt.size(part.modelData.nx, part.modelData.ny) }
                property variant positions: keys
                property variant source: atlas
                property vector4d tile: Qt.vector4d(modelData.u / atlas.width, modelData.v / atlas.height,
                    width / atlas.width, height / atlas.height)
                property vector4d sampling: Qt.vector4d(figure.position * Rig.frames / Rig.seconds,
                    Rig.frames, Rig.rows, Rig.stride)
                property vector4d grid: Qt.vector4d(modelData.nx, modelData.ny, modelData.start, 0)
                readonly property int partCode: ({
                    face: 1, eyes: 2, fringe: 3, hair_back: 4, hair_l: 5, hair_r: 6,
                    ear_l: 7, ear_r: 8, nose: 9, body: 10
                })[key] ?? 0
                property vector2d resolution: Qt.vector2d(atlas.width, atlas.height)
                property vector4d region: Qt.vector4d(modelData.x, modelData.y, partCode, 0)
                property vector4d pose: Qt.vector4d(figure.stroke.tilt, figure.stroke.nod,
                    figure.stroke.ears, figure.stroke.hair - figure.stroke.tilt)
                property vector4d mood: Qt.vector4d(figure.stroke.attention, figure.stroke.brow,
                    figure.stroke.smile, .74 * figure.stroke.warmth)
                property real lid: key === "eyes"
                    ? (1 - (1 - figure.blink) * (1 - figure.stroke.close)) * Rig.steps : 0
                vertexShader: figure.assets + "skin.vert.qsb"
                fragmentShader: figure.assets + "skin.frag.qsb"
            }
        }
    }
}
