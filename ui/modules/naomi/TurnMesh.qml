pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: rig
    required property string garment
    required property real angle
    required property real blink
    required property real phase
    required property real wear
    required property bool headphones
    readonly property url assets: Qt.resolvedUrl("../../assets/naomi/modular/")
    readonly property bool ready: portrait.status === Image.Ready && cloth.status === Image.Ready
    readonly property real sectorIndex: ((angle * 2/3) % 8 + 8) % 8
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
    readonly property vector4d activity: Qt.vector4d(sectorIndex, breath, weight(wave),
        3.92 * weight(wave - .13) + .67 * breath)
    readonly property vector4d pose: Qt.vector4d(1.75 * Math.sin(wave - .71), .8 * Math.sin(2*wave - .3),
        .034 * tilt(wave), 3.45 * (.72 * Math.sin(2*wave - .36) + .28 * Math.sin(3*wave - .19) - .58 * tilt(wave - .18)))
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
        property vector4d motion: rig.activity
        property vector4d idle: rig.pose
        property real blink: rig.blink
        property real depth: 1
        property real overlap: row >= 1376 && (rig.garment === "top" || rig.garment === "tank")
            ? 10 * Math.min(1, rig.edge * 2) : 0
        property vector4d sector: Qt.vector4d(row, head ? 1400 : 2432, height, y)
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
    Surface { row: 224; y: 8; height: 96; head: true; z: 7 }
    Surface { row: 320; y: 8; height: 96; head: true; z: 7 }
    Surface { row: 416; y: 72; height: 72; head: true; z: 6 }
    component Moon: Surface {
        head: true
        opacity: rig.headphones ? rig.wear : 0
        z: 6
    }
    Moon { row: 488; y: 20; height: 104 }
    Moon { row: 1280; y: 20; height: 104 }
    Moon { row: 592; y: 92; height: 96 }
    Moon { row: 688; y: 92; height: 96 }
    Moon { row: 784; y: 184; height: 128; opacity: rig.headphones ? 1 - rig.wear : 0 }
    Moon { row: 912; y: 184; height: 128; opacity: rig.headphones ? 1 - rig.wear : 0 }
}
