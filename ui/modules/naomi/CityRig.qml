pragma ComponentBehavior: Bound
import QtQuick

// Bind points are measured directly on the two drawings of the approved sheet.
// Knees, hands and shoes can travel beyond the torso without dragging its ink.
Item {
    id: rig
    width: 520; height: 1024
    required property real time
    required property real lookX
    required property real lookY
    required property real blink
    required property real affection
    required property real sleepy
    required property real surprise
    required property real sit
    required property real wave
    required property real waveTime
    readonly property bool seated: sit >= 0.5
    readonly property real origin: seated ? 536 : 0
    readonly property real breath: Math.sin(1.77*time)-0.18*Math.cos(3.54*time)
    readonly property real balance: Math.sin(1.04*time)+0.22*Math.sin(2*time)
    readonly property real lean: lookX*1.7 + balance*1.2 + 2*affection*Math.sin(time*3.6)
    readonly property real headTilt: lookX*5.6-lookY*1.7+Math.sin(time*1.59)*1.7
        +affection*(Math.sin(time*4.81)*3.5-6)-5*sleepy+3*surprise
    readonly property real step: Math.sin(time*2.67+0.22*Math.cos(time*1.2))
    readonly property bool ready: sheet.status === Image.Ready && body.status !== ShaderEffect.Error
        && sleeve.status !== ShaderEffect.Error && forearm.status !== ShaderEffect.Error
    readonly property point headCenter: {
        const b = body.skull, x = seated ? 816 : 263, y = seated ? 101 : 89;
        return Qt.point(x*b.x-y*b.y+b.z-origin,x*b.y+y*b.x+b.w);
    }
    function joint(parentBone: vector4d, x: real, y: real, angle: real, dx: real, dy: real): vector4d {
        const a = Math.PI*angle/180;
        const c = Math.cos(a)*parentBone.x-Math.sin(a)*parentBone.y;
        const s = Math.sin(a)*parentBone.x+Math.cos(a)*parentBone.y;
        return Qt.vector4d(c,s, parentBone.z+parentBone.x*dx-parentBone.y*dy
            +x*(parentBone.x-c)-y*(parentBone.y-s), parentBone.w+parentBone.y*dx
            +parentBone.x*dy+x*(parentBone.y-s)+y*(parentBone.x-c));
    }
    readonly property vector4d base: Qt.vector4d(1,0,0,0)
    readonly property vector4d pelvis: seated ? base : joint(base,260,418,-0.62*balance,
        9*balance,2*balance*balance+affection*3)
    readonly property vector4d spine: joint(pelvis,seated?815:260,seated?435:395,
        lean,0,-5*breath-6*surprise+5*sleepy+4*affection)
    Image {
        id: sheet
        visible: false
        smooth: false
        source: "../../assets/naomi/city/model.png"
    }
    component Part: ShaderEffect {
        id: piece
        required property int part
        required property rect crop
        x: crop.x-rig.origin; y: crop.y
        width: crop.width; height: crop.height
        mesh: GridMesh { resolution: Qt.size(Math.ceil(piece.width/5),Math.ceil(piece.height/5)) }
        property variant source: sheet
        property vector4d box: Qt.vector4d(crop.x,crop.y,crop.width,crop.height)
        property real weight: rig.affection
        property vector4d stateData: Qt.vector4d(part,rig.seated?1:0,rig.time,weight)
        property vector4d face: Qt.vector4d(rig.lookX,rig.lookY,rig.blink,rig.sleepy)
        property vector4d rootBone: rig.pelvis
        property vector4d chest: rig.spine
        property vector4d skull: rig.joint(chest,rig.seated?850:265,rig.seated?169:154,rig.headTilt,
            rig.lookX*2,rig.lookY*3+rig.affection*4)
        property vector4d upper: chest
        property vector4d lower: rootBone
        property vector4d tip: rig.base
        vertexShader: "../../assets/naomi/city/city.vert.qsb"
        fragmentShader: "../../assets/naomi/city/city.frag.qsb"
    }
    // The collar overlaps the shoulder. The lower sleeve can fold back over
    // the upper one without collapsing the fabric between opposing bones.
    Part {
        id: sleeve
        visible: !rig.seated
        part: 1
        weight: rig.wave
        crop: Qt.rect(68,208,118,204)
        readonly property real phase: 1.6*rig.time-0.86
        readonly property real sway: 4.5+3.2*Math.sin(phase)+6*rig.surprise
        readonly property real reach: rig.wave*(13-sway)
        upper: rig.joint(chest,180,230,sway+reach,0,0)
    }
    Part {
        id: body
        part: 0
        crop: rig.seated ? Qt.rect(509,9,568,625) : Qt.rect(68,9,383,549)
        upper: rig.joint(chest,752,247,1.9*rig.balance,0,0)
        lower: rig.joint(upper,680,315,2*Math.sin(rig.time*1.9),0,0)
        tip: rig.joint(lower,640,356,4*Math.sin(1.9*rig.time-0.4),0,0)
    }
    WavePalm {
        visible: !rig.seated && forearm.turn>0
        wrist: forearm.tip
        spread: Math.max(0,Math.min(1,forearm.turn))
    }
    Part {
        id: forearm
        visible: !rig.seated
        part: 5
        readonly property real turn: (rig.wave-0.28)/0.62
        weight: turn
        crop: Qt.rect(68,320,116,240)
        readonly property real bend: -2.5*Math.sin(sleeve.phase-0.76)+3*rig.affection
        readonly property real swing: 8.9*(rig.waveTime-0.64)
        lower: rig.joint(sleeve.upper,133,362,bend*(1-rig.wave)
            +rig.wave*(145+4*rig.wave*Math.sin(swing)),0,0)
        tip: rig.joint(lower,106,468,5*Math.sin(sleeve.phase-1.2)*(1-rig.wave)
            +rig.wave*(17+12*rig.wave*Math.sin(swing-0.45)),0,0)
    }
    Part {
        visible: !rig.seated
        part: 2
        crop: Qt.rect(329,195,124,365)
        readonly property real phase: 1.6*rig.time+0.86
        upper: rig.joint(chest,360,230,-4.5-3.2*Math.sin(phase)-6*rig.surprise,0,0)
        lower: rig.joint(upper,399,385,2.5*Math.sin(phase-0.76)-3*rig.affection,0,0)
        tip: rig.joint(lower,403,474,5*Math.sin(phase-1.2),0,0)
    }
    component Leg: Part {
        required property int side
        readonly property bool isLeft: side === -1
        part: isLeft ? 3 : 4
        crop: rig.seated ? (isLeft ? Qt.rect(511,428,160,371) : Qt.rect(610,495,265,512))
            : Qt.rect(isLeft?82:256,473,178,538)
        readonly property real beat: isLeft ? rig.step : Math.sin(rig.time*2.67-1.5)
        upper: rig.seated ? rig.base : rig.joint(rootBone,isLeft?208:316,465,2.1*rig.balance,0,0)
        lower: rig.seated ? rig.joint(upper,isLeft?605:751,isLeft?434:545,
            (isLeft?4:7)*beat*(1-0.8*rig.sleepy)+3*rig.affection,0,0)
            : rig.joint(upper,isLeft?189:319,641,-2.82*rig.balance,0,0)
        tip: rig.seated ? rig.joint(lower,isLeft?585:709,isLeft?617:812,
            4.4*Math.sin(2.67*rig.time+side-0.82),0,0) : rig.base
    }
    Leg { side: -1 }
    Leg { side: 1 }
}
