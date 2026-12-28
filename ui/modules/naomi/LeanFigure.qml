pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: actor

    // The eyes move first. The head follows slowly and stays inside the collar.
    required property point direction
    property bool musicPlaying: false
    property bool followPointer: false
    property bool pointerHere: false
    property point headDirection: direction
    property real phase: 0 // seconds since the scene became visible
    property int interval: 15
    readonly property real glanceTime: phase % interval
    readonly property bool looking: glanceTime >= 1.02 && glanceTime < 4.78
    // Subscribe just before the cue. Re-entering the output must not trigger
    // the remainder of a glance which began on another monitor.
    readonly property bool cue: looking && glanceTime >= 1.24
    property real glanceEnd: 3.96
    onCueChanged: glanceEnd = cue && followPointer && !pointerHere ? 0 : 3.96
    onPointerHereChanged: if (!pointerHere && cue && followPointer)
        glanceEnd = Math.min(glanceEnd, glanceTime)
    readonly property bool ready: ground.status === Image.Ready && jacket.status === Image.Ready
        && bob.status === Image.Ready && head.status === Image.Ready && whites.status === Image.Ready
        && irises.status === Image.Ready && lids.status === Image.Ready
    readonly property real breath: (1 - Math.cos(phase * 2 * Math.PI / 5)) / 2
    readonly property real turn: look(glanceTime, 0.13, 0.48)
    readonly property real gaze: look(glanceTime, 0, 0.14)
    readonly property real follow: look(glanceTime, 0.24, 0.58)
    readonly property real tilt: 3.8 - 4.3 * headDirection.x - 2.4 * headDirection.y
    readonly property real nod: Math.sin(phase * 2 * Math.PI / 5)

    function ease(t: real, width: real): real {
        const x = Math.max(0, Math.min(1, t / width));
        return x * x * (3 - 2 * x);
    }
    function look(t: real, delay: real, duration: real): real {
        const s = t - delay;
        if (glanceEnd <= 1.28) return 0;
        return ease(s - 1.28, duration) * (1 - ease(s - glanceEnd, duration));
    }
    function blink(t: real): real {
        return ease(t, 0.065) - ease(t - 0.104, 0.107);
    }

    component Part: Image {
        mipmap: true
        smooth: true
    }

    // Keep the weight on the same foot and the shoulder against the right edge.
    Item {
        scale: actor.height / 1568
        x: actor.width - 832 * scale
        // Both soles meet the baseline at source y=1530, above the transparent padding.
        y: actor.height - 1530 * scale
        transformOrigin: Item.TopLeft
        Part { id: ground; source: "../../assets/naomi/street/ground.png"; x: 150; y: 550 }
        Item {
            transform: Rotation {
                origin.x: 832; origin.y: 332
                angle: 1.26 * actor.breath
            }
            Item {
                id: skull
                x: 6 * actor.headDirection.x * actor.turn
                y: -2 * actor.breath + actor.headDirection.y * 7 * actor.turn
                transform: Rotation {
                    id: turnHead
                    origin.x: 668; origin.y: 240
                    angle: -actor.tilt * actor.turn + 0.6 * actor.nod - actor.breath
                }
                Part {
                    id: bob
                    source: "../../assets/naomi/street/bob.png"
                    x: 500; y: 0
                    transform: Rotation {
                        origin.x: 168; origin.y: 84
                        angle: 0.95 * actor.nod + 4 * (actor.turn - actor.follow)
                    }
                }
            }
            Part { id: jacket; source: "../../assets/naomi/street/jacket.png"; x: 400; y: 200 }
            Item {
                x: skull.x; y: skull.y
                transform: turnHead
                Item {
                    x: 8 * actor.headDirection.x * actor.turn
                    Part { id: whites; source: "../../assets/naomi/street/sclera.png"; x: 585; y: 140 }
                    Part {
                        id: irises
                        source: "../../assets/naomi/street/irises.png"
                        x: 585 - 2 + 10 * actor.direction.x * actor.gaze
                        y: 140 + 5 * actor.direction.y * actor.gaze
                    }
                    Part { id: head; source: "../../assets/naomi/street/head.png"; x: 510; y: 0 }
                    Part {
                        id: lids
                        source: "../../assets/naomi/street/blink.png"
                        x: 585; y: 140
                        opacity: actor.blink(actor.phase % 10 - 3.91) + actor.blink(actor.phase % 10 - 8.32)
                    }
                }
            }
        }
    }
}
