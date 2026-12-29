pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: rig
    required property string garment
    required property EdgeLean lean
    required property real angle
    required property real blink
    required property real phase
    required property real wear
    required property real bandOpacity
    required property real cupOpacity
    required property bool headphones
    required property bool ears
    readonly property url assets: Qt.resolvedUrl("../../assets/naomi/modular/")
    readonly property bool ready: portrait.status === Image.Ready && cloth.status === Image.Ready
    function sectorFor(turn: real): real { return ((turn * 2/3) % 8 + 8) % 8; }
    readonly property real sectorIndex: sectorFor(angle)
    readonly property bool rightward: sectorIndex < 4
    readonly property real wave: phase * Math.PI / 4
    readonly property real cycle: 2 * wave + .28 * Math.sin(wave - .67)
    readonly property real breath: .89 * Math.sin(cycle) + .13 * Math.sin(2 * cycle + .24)
    function weight(t: real): real {
        return .89 * Math.sin(t - .46) + .115 * Math.sin(3*t - 1.42) + .085 * Math.sin(2*t + .28);
    }
    function tilt(t: real): real {
        return .72 * Math.sin(t - .22) + .23 * Math.sin(2*t + .85) + .12 * Math.sin(3*t - .16);
    }
    readonly property real sway: 1 - .91 * lean.contact
    readonly property vector4d activity: Qt.vector4d(sectorIndex,
        breath + (lean.breath - breath) * lean.relax, sway * weight(wave),
        sway * (3.92 * weight(wave - .13) + .67 * breath))
    readonly property vector4d portraitMotion: Qt.vector4d(sectorFor(lean.headTurn),
        activity.y, activity.z, activity.w)
    readonly property vector4d leanPose: Qt.vector4d(lean.side, lean.turn, lean.relax,
        garment === "iris" ? 1 : garment === "base" ? -1 : 0)
    readonly property vector4d leanAnchor: Qt.vector4d(lean.shoulder, lean.hip, lean.headX, lean.contact)
    readonly property vector4d pose: Qt.vector4d(1.75 * Math.sin(wave - .71), .8 * Math.sin(2*wave - .3),
        .034 * tilt(wave), 53 * lean.drift + 3.45 * (.72 * Math.sin(2*wave - .36)
            + .28 * Math.sin(3*wave - .19) - .58 * tilt(wave - .18)))
    Image {
        id: portrait
        source: rig.assets + "turn-portrait.png"
        mipmap: true
        visible: false
    }
    Image {
        id: cloth
        source: rig.assets + "turn-" + rig.garment + ".png"
        mipmap: true
        visible: false
    }
    component Surface: ShaderEffect {
        id: layerMesh
        required property int row
        property bool head: false
        property variant source: head ? portrait : cloth
        readonly property bool followsHead: head && (row < 784 || row >= 1280)
        readonly property bool nearLeg: (row === 1376) === rig.rightward
        property vector4d motion: followsHead && rig.lean.active ? rig.portraitMotion : rig.activity
        property vector4d support: rig.leanPose
        property vector4d stride: row >= 1376 ? rig.lean.foot(nearLeg) : Qt.vector4d(0, 0, 0, 0)
        property vector4d anchor: rig.leanAnchor
        property vector4d response: Qt.vector4d(rig.lean.pitch + .11 * rig.lean.stroke.tilt * rig.lean.side,
            (row === 320 ? rig.lean.stroke.farEar : rig.lean.stroke.ears)
                + .16 * rig.lean.relax * Math.sin(3 * rig.lean.wave + (row === 320 ? .6 : 0)),
            rig.lean.stroke.smile, rig.lean.stroke.warmth)
        property vector4d idle: rig.pose
        property real blink: rig.blink
        property real depth: 1
        property real overlap: row >= 1376 && (rig.garment === "top" || rig.garment === "tank")
            ? 10 * Math.min(1, rig.edge * 2) : 0
        property vector4d sector: Qt.vector4d(row, head ? 1400 : rig.garment === "base" ? 2944 : 2432, height, y)
        width: 420
        visible: rig.ready && opacity > 0 && depth > 0
        mesh: GridMesh { resolution: Qt.size(12, layerMesh.height) }
        vertexShader: rig.assets + "turn.vert.qsb"
        fragmentShader: rig.assets + "turn.frag.qsb"
    }
    Surface { row: 1376; y: 524; height: 528; z: rig.rightward ? 2 : 1 }
    Surface { row: 1904; y: 524; height: 528; z: rig.rightward ? 1 : 2 }
    Surface { row: 0; y: 156; height: 512; z: 3 }
    // At the front and back both cuffs overlap the coat. The far
    // sleeve slips behind it before the arms cross the torso.
    readonly property real edge: Math.abs(Math.sin(sectorIndex * Math.PI / 4))
    readonly property real cuff: garment === "iris" ? 1 - Math.min(1, edge * 2.3) : 0
    readonly property real forward: garment === "iris" ? 1 : Math.min(1, edge * 3)
    component Arm: Surface { y: 192; height: 432 }
    Arm { row: rig.rightward ? 944 : 512; z: 0; visible: rig.ready && rig.cuff < 1 }
    Arm { row: rig.rightward ? 512 : 944; z: 0; visible: rig.ready && rig.forward < 1 }
    Arm { row: rig.rightward ? 512 : 944; z: 4; depth: rig.forward }
    Arm { row: rig.rightward ? 944 : 512; z: 4; depth: rig.cuff }
    Surface { row: 0; height: 224; head: true; z: 5 }
    component Ear: Surface {
        head: true
        y: 8
        height: 96
        z: 7
        opacity: rig.ears ? 1 : 0
    }
    Ear { row: 224 }
    Ear { row: 320 }
    Surface { row: 416; y: 72; height: 72; head: true; z: 6 }
    component Moon: Surface {
        head: true
        opacity: rig.headphones ? rig.bandOpacity : 0
        z: 6
    }
    Moon { row: 488; y: 20; height: 104 }
    Moon { row: 1280; y: 20; height: 104 }
    // Project the same 28 → 68 px spread and 117 px lift as carry.glsl.
    // In profile the cups also travel 56 px back from the chest to the ears.
    readonly property real yaw: sectorIndex * Math.PI / 4
    readonly property real facing: Math.cos(yaw)
    readonly property real recession: (56 - 36 * Math.abs(facing)) * Math.sin(yaw)
    component Cup: Moon {
        id: cup
        required property int side
        readonly property bool neck: row >= 784
        readonly property real travel: rig.wear - (neck ? 0 : 1)
        // Only the fixed nape of the band is visible at the rear.
        readonly property real shift: neck ? Math.min(1, Math.max(0, 1 + 1.5 * rig.facing)) : 1
        // Keep one shell opaque throughout the handoff between textures.
        opacity: rig.headphones ? Math.min(1, 2 * (neck ? 1 - rig.cupOpacity : rig.cupOpacity)) : 0
        transform: Translate {
            x: cup.shift * (cup.side * rig.facing * (40 * cup.travel + 18 * Math.sin(Math.PI * rig.wear))
                - rig.recession * cup.travel)
            y: -117 * cup.travel * cup.shift
        }
    }
    Cup { row: 784; side: -1; y: 184; height: 128 }
    Cup { row: 912; side: 1; y: 184; height: 128 }
    Cup { row: 592; side: -1; y: 92; height: 96 }
    Cup { row: 688; side: 1; y: 92; height: 96 }
}
