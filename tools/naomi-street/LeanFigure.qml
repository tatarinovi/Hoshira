pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: actor

    // Unit vector from the eyes towards the active window, in display axes.
    required property point direction
    property real phase: 0 // seconds, two breaths
    readonly property bool ready: ground.status === Image.Ready && jacket.status === Image.Ready
        && bob.status === Image.Ready && head.status === Image.Ready && whites.status === Image.Ready
        && irises.status === Image.Ready && lids.status === Image.Ready
    readonly property real breath: (1 - Math.cos(phase * 2 * Math.PI / 5)) / 2
    readonly property real turn: look(phase, 0.13, 0.48)
    readonly property real gaze: look(phase, 0, 0.14)
    readonly property real follow: look(phase, 0.24, 0.58)
    readonly property real tilt: 3.8 - 4.3 * direction.x - 1.3 * direction.y
    readonly property real nod: Math.sin(phase * 2 * Math.PI / 5)

    function ease(t: real, width: real): real {
        const x = Math.max(0, Math.min(1, t / width));
        return x * x * (3 - 2 * x);
    }
    function look(t: real, delay: real, duration: real): real {
        const s = t - delay;
        return ease(s - 1.28, duration) - ease(s - 3.96, duration)
             + ease(s - 6.18, duration) - ease(s - 8.13, duration);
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
        Part { id: ground; source: "lean/ground.png"; x: 150; y: 550 }
        Item {
            transform: Rotation {
                origin.x: 832; origin.y: 332
                angle: 1.26 * actor.breath
            }
            Item {
                id: skull
                x: 6 * actor.direction.x * actor.turn
                y: -2 * actor.breath + actor.direction.y * 5 * actor.turn
                transform: Rotation {
                    id: turnHead
                    origin.x: 668; origin.y: 240
                    angle: -actor.tilt * actor.turn + 0.6 * actor.nod - actor.breath
                }
                Part {
                    id: bob
                    source: "lean/bob.png"
                    x: 500; y: 0
                    transform: Rotation {
                        origin.x: 168; origin.y: 84
                        angle: 0.95 * actor.nod + 4 * (actor.turn - actor.follow)
                    }
                }
            }
            Part { id: jacket; source: "lean/jacket.png"; x: 400; y: 200 }
            Item {
                x: skull.x; y: skull.y
                transform: turnHead
                Item {
                    x: 8 * actor.direction.x * actor.turn
                    Part { id: whites; source: "lean/sclera.png"; x: 585; y: 140 }
                    Part {
                        id: irises
                        source: "lean/irises.png"
                        x: 585 - 2 + 10 * actor.direction.x * actor.gaze
                        y: 140 + 5 * actor.direction.y * actor.gaze
                    }
                    Part { id: head; source: "lean/head.png"; x: 510; y: 0 }
                    Part {
                        id: lids
                        source: "lean/blink.png"
                        x: 585; y: 140
                        opacity: actor.blink(actor.phase - 3.91) + actor.blink(actor.phase - 6.12)
                    }
                }
            }
        }
    }
}
