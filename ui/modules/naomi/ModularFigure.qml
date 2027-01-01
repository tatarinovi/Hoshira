pragma ComponentBehavior: Bound
import QtQuick
import "../../assets/naomi/modular/RigData.js" as Rig

// One time source for every surface, even when the upper garment changes.
Item {
    id: figure
    property string outfit: "cargo"
    property string upper: "top"
    property bool base: false
    property bool ears: true
    property bool playing: true
    property bool held: false
    property real touch: 0
    property real turn: 0
    readonly property EdgeLean lean: EdgeLean {
        stroke: figure.stroke
        animated: !figure.still && !figure.software
        iris: figure.garment === "iris"
        occupied: figure.headphones && figure.musicPhase !== (figure.listening ? 1 : 0)
        moving: figure.held || figure.turn !== 0
    }
    readonly property real bodyTurn: lean.active ? lean.side * 3 * lean.turn : turn
    readonly property real angle: bodyTurn - 12 * Math.round(bodyTurn / 12)
    // Keep the same arm pose when a full turn passes through 360° mid-gesture.
    readonly property bool projected: (angle !== 0 || (turn !== 0 && take > 0))
        && ((projection.item as TurnMesh)?.ready ?? false)
    property bool headphones: false
    property bool listening: false
    // One reversible gesture. Hands approach first, carry the earcups
    // together through the middle, then leave the headset in place.
    property real musicPhase: 0
    property bool still: !playing
    readonly property real wear: stroke.ease(.30, .72, musicPhase)
    readonly property real bandOpacity: stroke.ease(.71, .97, wear)
    readonly property real cupOpacity: stroke.ease(.14, .36, wear)
    readonly property real take: stroke.ease(0, .30, musicPhase) * (1 - stroke.ease(.72, 1, musicPhase))
        * (1 - stroke.ease(0, .23, raised))
    readonly property real contact: stroke.ease(.46, .54, take)
    onHeadphonesChanged: if (still || !headphones) musicPhase = headphones && listening ? 1 : 0
    onStillChanged: if (still) {
        musicPhase = headphones && listening ? 1 : 0;
        rise = 0;
    }
    onListeningChanged: if (still) musicPhase = headphones && listening ? 1 : 0
    property real swing: 0
    property real rise: 0
    readonly property real raised: rise * rise * (3 - 2 * rise)
    // Swap silhouettes once the fingers have curled into the palm.
    readonly property real curl: stroke.ease(.31, .60, raised)
    readonly property real grasp: curl === 1 ? 1 : 0
    property point cursor: Qt.point(-1, -1)
    property bool cursorHere: false
    readonly property HeadStroke stroke: HeadStroke {
        earTargets: figure.ears
        chestCenter: Qt.point(320 + figure.lean.ribX - figure.lean.headX, 274)
    }
    function feedCursor(): void {
        if (!held && cursorHere && canvas.scale > 0)
            stroke.sample((cursor.x - canvas.x) / canvas.scale + 110 - lean.headX,
                (cursor.y - canvas.y) / canvas.scale + 6);
        else stroke.leave();
    }
    onCursorChanged: if (cursorHere) feedCursor()
    onCursorHereChanged: feedCursor()
    onHeldChanged: stroke.leave()
    onHeightChanged: stroke.leave()
    onWidthChanged: stroke.leave()
    function advance(dt: real): void {
        if (dt <= 0) return;
        phase = (phase + dt) % Rig.seconds;
        stroke.advance(dt);
        lean.advance(dt);
        if (headphones && !lean.active)
            musicPhase = Math.min(1, Math.max(0, musicPhase + (listening ? dt : -dt) / 1.46));
        rise = held ? Math.min(1, rise + dt / .34) : Math.max(0, rise - dt / .435);
    }
    property real phase: 0.63
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
    readonly property string garment: base ? "base" : outfit === "iris" ? "iris" : upper === "tank" ? "tank" : "top"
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
    implicitWidth: height * 420 / 1044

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
            ears: figure.ears
            headphones: figure.headphones
            listening: figure.listening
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
    Loader {
        id: projection
        active: !figure.software && (figure.turn !== 0 || figure.lean.active)
        visible: figure.projected
        width: canvas.width
        height: canvas.height
        scale: canvas.scale
        x: canvas.x
        y: canvas.y
        z: 1
        transformOrigin: Item.TopLeft
        sourceComponent: TurnMesh {
            garment: figure.garment
            angle: figure.angle
            ears: figure.ears
            lean: figure.lean
            blink: figure.lean.active ? 1 - (1 - figure.blink) * (1 - figure.stroke.close) : figure.blink
            phase: figure.phase
            wear: figure.wear
            take: figure.take
            bandOpacity: figure.bandOpacity
            cupOpacity: figure.cupOpacity
            headphones: figure.headphones
        }
    }
    Item {
        id: canvas
        visible: !figure.projected
        width: 420
        height: 1044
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
                readonly property bool fingers: key === "hand_l" || key === "hand_r"
                readonly property bool fist: modelData.group === "grip"
                readonly property bool cuff: key === "lower_l" || key === "lower_r"
                readonly property bool extended: key === "reach_l" || key === "reach_r"
                readonly property bool outerArm: key === "arm_l" || key === "arm_r"
                opacity: {
                    if (fist) return figure.grasp;
                    if (fingers) return (1 - figure.grasp) * (1 - figure.contact);
                    if (cuff) return 1 - figure.stroke.ease(.04, .17, figure.take);
                    if (key === "socket") return figure.stroke.ease(0, .08, figure.raised);
                    if (extended) return figure.stroke.ease(0, .09, figure.take);
                    if (key === "hold_l" || key === "hold_r") return figure.contact;
                    if (key === "band") return figure.bandOpacity;
                    if (key === "neck_l" || key === "neck_r") return 1 - figure.stroke.ease(.19, .63, figure.wear);
                    if (key === "worn_l" || key === "worn_r") return figure.cupOpacity;
                    return 1;
                }
                // Change depth out to the sides, before crossing the ears.
                z: key === "bracelet" && figure.take > 0 ? 3 :
                    fingers && figure.take > .12 ? 1 :
                    figure.raised > .48 && (fist || fingers || cuff || key === "bracelet") ? 2 : 0
                visible: {
                    switch (modelData.group) {
                    case "": return true;
                    case "ears": return figure.ears;
                    case "socket": return figure.raised > 0 && figure.garment !== "iris";
                    case "headset": return figure.headphones && opacity > 0;
                    case "grip": return figure.grasp > 0;
                    case "dressed": return !figure.base;
                    case "cargo": return !figure.base && figure.garment !== "iris";
                    default: return modelData.group === figure.garment;
                    }
                }
                x: modelData.x - 110
                y: modelData.y - 6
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
                    ear_l: 7, ear_r: 8, nose: 9, body: 10,
                    arm_l: 11, hand_l: 11, lower_l: 11, arm_r: 12, hand_r: 12, lower_r: 12, bracelet: 12,
                    sleeve_l: 13, sleeve_back_l: 13, sleeve_r: 14, sleeve_back_r: 14,
                    haori_l: 15, haori_r: 15, haori_back: 15, skirt: 15, strap: 16, tail_back: 16, tail_front: 16,
                    grip_l: 17, grip_r: 18, socket: 28, neck_l: 19, neck_r: 20, band: 21,
                    worn_l: 22, worn_r: 23, hold_l: 24, hold_r: 25, reach_l: 26, reach_r: 27
                })[key] ?? 0
                property vector2d resolution: Qt.vector2d(atlas.width, atlas.height)
                property vector4d region: Qt.vector4d(modelData.x, modelData.y, partCode,
                    outerArm ? (figure.garment === "iris" ? 2 : 1) : key === "bracelet" ? 3 : fingers ? 4 :
                        extended && figure.garment === "iris" ? 5 : 0)
                property vector4d pose: Qt.vector4d(figure.stroke.tilt, figure.stroke.nod - 3 * figure.touch,
                    key === "ear_r" ? figure.stroke.farEar : figure.stroke.ears, figure.stroke.hair - figure.stroke.tilt)
                property vector4d mood: Qt.vector4d(Math.max(figure.stroke.attention, figure.touch), Math.max(figure.stroke.brow, .65 * figure.touch),
                    Math.max(figure.stroke.smile, figure.touch), Math.max(figure.stroke.warmth, .55 * figure.touch))
                property vector4d bodyPose: Qt.vector4d(figure.stroke.reach, figure.stroke.hug,
                    figure.stroke.lift, figure.stroke.drape)
                property vector2d music: Qt.vector2d(figure.wear, figure.take)
                property vector4d carry: Qt.vector4d(figure.raised, figure.swing, Math.max(-.5, Math.min(.5, figure.angle)), figure.curl)
                property vector2d glance: Qt.vector2d(figure.stroke.shy * figure.stroke.side, figure.stroke.shy)
                property real lid: key === "eyes"
                    ? (1 - (1 - figure.blink) * (1 - figure.stroke.close)) * Rig.steps : 0
                vertexShader: figure.assets + "skin.vert.qsb"
                fragmentShader: figure.assets + "skin.frag.qsb"
            }
        }
    }
}
