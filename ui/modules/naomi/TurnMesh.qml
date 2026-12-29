pragma ComponentBehavior: Bound
import QtQuick

// Angular charts are per surface. Only the near arm passes over the
// torso, except for the two broad cuffs visible from behind and in front.
Item {
    id: rig
    required property string garment
    required property real angle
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
    readonly property vector4d activity: Qt.vector4d(sectorIndex, breath,
        5.6 * (.89 * Math.sin(wave - .46) + .115 * Math.sin(3 * wave - 1.42) + .085 * Math.sin(2 * wave + .28)),
        1.75 * Math.sin(wave - .71))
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
        id: surface
        required property int row
        property bool head: false
        property variant source: head ? portrait : cloth
        property vector4d motion: rig.activity
        property vector4d sector: Qt.vector4d(row, head ? 640 : 1760, height, y)
        width: 420
        visible: rig.ready && opacity > 0
        mesh: GridMesh { resolution: Qt.size(16, Math.ceil(surface.height / 3)) }
        vertexShader: rig.assets + "turn.vert.qsb"
        fragmentShader: rig.assets + "turn.frag.qsb"
    }
    Surface { row: 0; y: 156; height: 896; z: 1 }
    Surface { row: 896; y: 192; height: 432; z: rig.rightward ? 2 : 0 }
    Surface { row: 1328; y: 192; height: 432; z: rig.rightward ? 0 : 2 }
    Surface { row: 0; height: 228; head: true; z: 3 }
    Surface { row: 232; height: 228; head: true; z: 4; opacity: rig.headphones ? rig.wear : 0 }
    Surface { row: 464; y: 152; height: 176; head: true; z: 4; opacity: rig.headphones ? 1 - rig.wear : 0 }
}
