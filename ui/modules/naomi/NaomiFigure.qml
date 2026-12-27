pragma ComponentBehavior: Bound
import QtQuick

// One clock for the skeleton, facial animation and strokes. Tests advance it
// offline to render the same reactions without sending synthetic system input.
Item {
    id: actor
    property bool seated: false
    property bool playing: true
    property bool onSill: false
    property bool carried: false
    implicitHeight: 380
    implicitWidth: height * 520 / 1024
    readonly property real seatHeight: height * 567/1024
    readonly property point head: Qt.point(rig.headCenter.x*rig.scale, rig.y+rig.headCenter.y*rig.scale)
    readonly property real radius: height*0.081
    readonly property bool ready: rig.ready
    property real pose: 0
    readonly property real sit: ease(pose)
    readonly property bool transitioning: seated ? pose < 1 : pose > 0
    property real waveStart: 0.45
    readonly property real greeting: ease((seconds-waveStart)/0.64)*ease((waveStart+2.4-seconds)/0.72)
    function ease(t: real): real {
        const x = Math.max(0, Math.min(1,t));
        return x*x*(3-2*x);
    }
    function greet(): void {
        if (greeting <= 0 && !transitioning) waveStart = seconds;
        perk();
    }
    Component.onCompleted: pose = seated ? 1 : 0
    property real seconds: 0
    property real lookX: 0
    property real lookY: 0
    property real blink: 0
    property real affection: 0
    property real sleepy: 0
    property real surprise: 0

    property real nextBlink: 2.18
    property real startleUntil: -1
    property real strokeUntil: -1
    property real lastTouch: 0
    property real lastStroke: -1
    property real heartStart: -10
    property real strokeLength: 0
    property point lastPoint
    property bool following: false
    property real aimX: 0
    property real aimY: 0
    function headAt(x: real, y: real): bool {
        return Math.hypot(x-head.x, y-head.y) < radius*1.09;
    }
    function leave(): void {
        following = false;
        lastStroke = -1;
        strokeLength = 0;
    }
    function pointAt(x: real, y: real): void {
        following = true;
        lastTouch = seconds;
        aimX = Math.max(-1, Math.min(1, (x-head.x)/radius));
        aimY = Math.max(-1, Math.min(1, (y-head.y)/radius));
        if (carried || !headAt(x,y)) {
            lastStroke = -1;
            strokeLength = 0;
            return;
        }
        if (lastStroke < 0 || seconds-lastStroke > 0.32) strokeLength = 0;
        else strokeLength += Math.min(0.22, Math.hypot(x-lastPoint.x,y-lastPoint.y)/radius);
        lastPoint = Qt.point(x,y);
        lastStroke = seconds;
        if (strokeLength > 0.83) {
            strokeLength = 0;
            strokeUntil = seconds + 1.17;
            if (seconds-heartStart > 1.55) heartStart = seconds;
        }
    }
    function perk(): void {
        lastTouch = seconds;
        startleUntil = seconds + 0.34;
    }
    onSeatedChanged: { leave(); perk(); }
    onCarriedChanged: if (carried) perk()
    function advance(dt: real): void {
        seconds += dt;
        pose = Math.min(1,Math.max(0,pose + (seated ? 1 : -1)*dt/0.64));
        const t = seconds;
        const awake = following || carried;
        const doze = !awake && t-lastTouch > 36;
        const gaze = 1-Math.exp(-dt*10);
        lookX += ((awake ? aimX : 0.29*Math.sin(t*0.74)) - lookX)*gaze;
        lookY += ((awake ? aimY : 0.21*Math.sin(t*0.57)) - lookY)*gaze;
        sleepy += ((doze ? 1 : 0)-sleepy)*(1-Math.exp(-dt*(doze ? 1.4 : 6)));
        const pet = t < strokeUntil && !carried;
        affection += ((pet ? 1 : 0)-affection)*(1-Math.exp(-dt*(pet ? 10 : 3.8)));
        const alert = carried || t < startleUntil;
        surprise += ((alert ? 1 : 0)-surprise)*(1-Math.exp(-dt*(alert ? 12 : 5)));
        const elapsed = t-nextBlink;
        blink = Math.max(0,Math.min(1, elapsed/0.062,(0.195-elapsed)/0.092));
        if (elapsed > 0.2) nextBlink += 3.7 + Math.sin(nextBlink*3.27)*1.4;
    }
    Timer {
        id: clock
        property double lastTime
        interval: actor.sleepy > 0.99 && !actor.following ? 65 : 20
        running: actor.playing && actor.visible
        repeat: true
        onRunningChanged: lastTime = Date.now()
        onTriggered: {
            const now = Date.now();
            actor.advance(Math.min(0.1, Math.max(0, (now-lastTime)/1000)));
            lastTime = now;
        }
    }

    // A floating rail provides a seat even with a maximized client.
    Rectangle {
        opacity: actor.onSill ? 0 : actor.ease(actor.sit*2)
        y: actor.seatHeight - 1
        width: actor.width*1.13
        anchors.horizontalCenter: parent.horizontalCenter
        height: Math.max(6,actor.height*0.022)
        radius: height/2
        color: "#da332f43"
        border.width: 1
        border.color: "#a5ceb7f9"
    }
    CityRig {
        id: rig
        transformOrigin: Item.TopLeft
        scale: actor.height / height
        y: scale*(12*actor.sit+26*Math.sin(Math.PI*actor.sit))
        // The artist supplied two distinct views, not intermediate turns.
        opacity: actor.ease(Math.abs(actor.pose-0.5)*5)
        time: actor.seconds
        lookX: actor.lookX
        lookY: actor.lookY
        blink: actor.blink
        sleepy: actor.sleepy
        affection: actor.affection
        surprise: actor.surprise
        sit: actor.sit
        wave: actor.greeting * (1-actor.affection) * (1-actor.sit)
        waveTime: actor.seconds-actor.waveStart
    }
    Repeater {
        model: 3
        Text {
            required property int index
            readonly property real progress: (actor.seconds-actor.heartStart-index*0.18)/1.04
            visible: progress > 0 && progress < 1
            opacity: visible ? Math.min(1, progress*6, (1-progress)*2.8) : 0
            color: index === 1 ? "#efb5dc" : "#d0acff"
            text: "♥"
            font.pixelSize: Math.round(actor.radius*(index === 1 ? 0.36 : 0.47))
            x: actor.head.x + actor.radius*(1.1 + index*0.26 + progress*0.33 + Math.sin(progress*6)*0.13)
            y: actor.head.y - actor.radius*(0.2+progress*1.7)
            rotation: index === 1 ? 17 : -11
            scale: visible ? Math.min(1, progress*4) : 0
        }
    }
}
