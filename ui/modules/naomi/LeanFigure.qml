pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: actor

    // The eyes move first. The head follows slowly and stays inside the collar.
    required property point direction
    property bool musicPlaying: false
    property bool animateHeadphones: true
    property bool automaticPoses: false
    readonly property real headphonesProgress: musicRig.progress
    readonly property int pose: stance.pose
    readonly property bool changingPose: stance.changing
    readonly property bool wearHeadphones: !automaticPoses || (pose === 0 && !changingPose) ? musicPlaying : stance.worn
    function blendPose(lean: real, pockets: real, back: real): real {
        return stance.blend(lean, pockets, back);
    }
    function requestPose(target: int): void { stance.requestPose(target); }
    function nextPose(): void { stance.nextPose(); }
    readonly property int restingPose: stance.restingPose
    readonly property real bodyScale: restingPose ? 1.625 : 1
    readonly property real bodyX: restingPose === 1 ? 135 : 228
    readonly property real bodyY: 1530 - 952 * bodyScale
    // Shared neck anchors in the three body drawings. The vertical arc
    // follows the weight transfer in the leg and sleeve tracks.
    readonly property real jawX: stance.blend(667, 486, 502.625)
    readonly property real jawY: stance.blend(249, 243, 249.5) + 12 * stance.weight
    readonly property bool stepping: stance.moving && sheet.status === Image.Ready
    readonly property string folder: "../../assets/naomi/street/"
        + (restingPose === 1 ? "pose-a/" : restingPose === 2 ? "pose-b/" : "")
    StreetStance {
        id: stance
        enabled: actor.automaticPoses
        phase: actor.phase
        interval: actor.interval
        glanceTime: actor.glanceTime
        listening: actor.musicPlaying
        busy: actor.headphonesProgress !== (actor.wearHeadphones ? 1 : 0)
    }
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
    readonly property bool ready: sheet.status !== Image.Loading
        && ground.status === Image.Ready && jacket.status === Image.Ready
        && bob.ready && head.status === Image.Ready && whites.status === Image.Ready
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

    // All three drawings share the same baseline, face and hair.
    Item {
        scale: actor.height / 1568
        x: actor.width - 832 * scale
        // Both soles meet the baseline at source y=1530, above the transparent padding.
        y: actor.height - 1530 * scale
        transformOrigin: Item.TopLeft
        Part {
            id: ground
            visible: !actor.stepping
            source: actor.folder + "ground.png"
            transformOrigin: Item.TopLeft
            scale: actor.bodyScale
            x: actor.restingPose ? actor.bodyX : 150
            y: actor.restingPose ? actor.bodyY : 550
        }
        Item {
            y: actor.restingPose ? -4 * actor.breath * stance.sway : 0
            transform: Rotation {
                origin.x: actor.restingPose ? actor.jawX : 832
                origin.y: actor.restingPose ? 570 : 332
                angle: stance.sway * (actor.restingPose ? 0.32 * actor.nod : 1.26 * actor.breath)
            }
            Item {
                id: skull
                x: actor.jawX - 667 + 6 * actor.headDirection.x * actor.turn
                y: actor.jawY - 249 - 2 * actor.breath + actor.headDirection.y * 7 * actor.turn
                transform: Rotation {
                    id: turnHead
                    origin.x: 668; origin.y: 240
                    angle: stance.blend(0, 0, -3) - actor.tilt * actor.turn + 0.6 * actor.nod - actor.breath
                        + 1.5 * stance.weight * stance.direction
                }
                StreetHair {
                    id: bob
                    x: 500; y: 0
                    nod: actor.nod
                    turn: actor.turn + 0.32 * stance.direction * stance.weight
                    follow: actor.follow
                    phase: actor.phase
                }
                Part {
                    source: "../../assets/naomi/street/headband.png"
                    visible: musicRig.raised > 0
                    opacity: actor.ease(musicRig.raised - 0.56, 0.44)
                    x: 537; y: -8
                    transform: Rotation {
                        origin.x: 130; origin.y: 180
                        axis.x: 1; axis.y: 0; axis.z: 0
                        angle: 90 * (1 - musicRig.raised)
                    }
                }
            }
            // The current pair alone is decoded. A frame covers the body
            // from the collar to the soles. Hair stays behind the collar.
            Item {
                // Keep the previous row of soles out of the mipmap filter.
                x: 132; y: 162
                width: 700; height: 1368
                clip: true
                visible: actor.stepping
                Image {
                    id: sheet
                    mipmap: true
                    source: actor.changingPose ? "../../assets/naomi/street/" + stance.sheet + ".png" : ""
                    asynchronous: true
                    cache: false
                    width: 700 * 10; height: 1400 * stance.rows
                    x: -(stance.frame % 10) * 700
                    y: -32 - Math.floor(stance.frame / 10) * 1400
                }
            }
            Part {
                id: jacket
                visible: !actor.stepping
                source: actor.folder + (actor.restingPose ? "jacket-listening.png" : "jacket.png")
                transformOrigin: Item.TopLeft
                scale: actor.bodyScale
                x: actor.restingPose ? actor.bodyX : 400
                y: actor.restingPose ? actor.bodyY : 200
            }
            Part {
                source: "../../assets/naomi/street/folded.png"
                x: 400; y: 391
                visible: !actor.stepping && actor.restingPose === 0 && musicRig.active < 1
                opacity: 1 - musicRig.active
                z: 2
            }
            Part {
                source: "../../assets/naomi/street/open.png"
                x: 400; y: 391
                visible: musicRig.active > 0
            }
            Part {
                source: "../../assets/naomi/street/collar-band.png"
                x: actor.jawX - 68
                y: actor.jawY - 2 - musicRig.raised * 40
                opacity: 1 - actor.ease(musicRig.raised, 0.27)
            }
            // Far cushion behind the fringe and cheek. The crescent
            // points away from us once the cup has swivelled onto the ear.
            Part {
                source: "../../assets/naomi/street/cup-far.png"
                x: musicRig.cupL.x - 38; y: musicRig.cupL.y - 72
                transform: Rotation { origin.x: 38; origin.y: 72; angle: turnHead.angle - 5 }
                opacity: musicRig.fitted
            }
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
            // Shoulder, elbow and wrist are rigid links. The far forearm opens
            // first so that the other hand can clear the fold of the sleeve.
            Item {
                id: musicRig
                readonly property real active: actor.ease(Math.min(progress, 1 - progress), .081)
                property real progress: actor.wearHeadphones ? 1 : 0
                Behavior on progress {
                    enabled: actor.animateHeadphones
                    SmoothedAnimation {
                        velocity: 1000 / 1350
                        maximumEasingTime: 24
                        reversingMode: SmoothedAnimation.Immediate
                    }
                }
                readonly property real raised: actor.ease(progress - 0.31, 0.38)
                readonly property real fitted: actor.ease(raised - 0.42, 0.46)
                readonly property real spread: Math.sin(Math.PI * raised)
                readonly property real stretch: raised + 0.17 * spread
                // Rotate the target points about the same pivot as the face.
                // mapToItem alone does not subscribe to changes of the transform.
                function ear(px: real, py: real): point {
                    const a = turnHead.angle * Math.PI / 180;
                    const dx = px - 668 + 8 * actor.headDirection.x * actor.turn;
                    const dy = py - 240;
                    return Qt.point(668 + skull.x + Math.cos(a) * dx - Math.sin(a) * dy,
                        240 + skull.y + Math.sin(a) * dx + Math.cos(a) * dy);
                }
                readonly property point earL: ear(582, 184)
                readonly property point earR: ear(756, 177)
                // The folded earcups hang forward from the hinges at the neck.
                // Use the neck pivot, not the head tilt, for their resting position.
                readonly property real collar: actor.jawY + 79
                readonly property real leftRest: actor.jawX - 37
                readonly property real rightRest: actor.jawX + 45
                readonly property point cupL: Qt.point(leftRest + (earL.x - leftRest) * stretch,
                    collar + (earL.y - collar) * raised)
                readonly property point cupR: Qt.point(rightRest + (earR.x - rightRest) * stretch,
                    collar + (earR.y - collar) * raised)
                Part {
                    source: "../../assets/naomi/street/cup-left.png"
                    x: musicRig.cupL.x - 38; y: musicRig.cupL.y - 43
                    rotation: -14 + 9 * musicRig.raised
                    opacity: 1 - musicRig.fitted
                    transform: Rotation {
                        origin.x: 38; origin.y: 43
                        axis.x: 0; axis.y: 1; axis.z: 0
                        angle: 76 * musicRig.fitted
                    }
                }
                Part {
                    source: "../../assets/naomi/street/cup-right.png"
                    x: musicRig.cupR.x - 38; y: musicRig.cupR.y - 43
                    rotation: 14 - 9 * musicRig.raised
                    opacity: 1 - musicRig.fitted
                }
                Part {
                    source: "../../assets/naomi/street/cup-near.png"
                    x: musicRig.cupR.x - 38; y: musicRig.cupR.y - 72
                    transform: Rotation { origin.x: 38; origin.y: 72; angle: turnHead.angle + 5 }
                    opacity: musicRig.fitted
                }

                Repeater {
                    model: 2
                    delegate: Item {
                        id: arm
                        visible: musicRig.active > 0
                        required property int index
                        readonly property bool striped: index === 0
                        readonly property real side: striped ? 1 : -1
                        readonly property real delay: striped ? .032 : 0
                        readonly property real reach: actor.ease(musicRig.progress - delay, .26)
                            * actor.ease(1 - musicRig.progress - delay, .26)
                        readonly property point cup: striped ? musicRig.cupL : musicRig.cupR
                        readonly property real turn: striped
                            ? (-61 - 18 * musicRig.raised) * reach
                            : (58 + 13 * musicRig.raised) * reach
                        readonly property point wrist: striped ? Qt.point(673, 517) : Qt.point(578, 458)
                        readonly property real tx: cup.x - side * (35 - 15 * musicRig.raised)
                        readonly property real ty: cup.y + 40
                        x: wrist.x + (tx - wrist.x) * reach - (striped ? 0 : 28 * Math.sin(Math.PI * reach))
                        y: wrist.y + (ty - wrist.y) * reach
                        Item {
                            width: 70
                            height: 77 + arm.reach * (25 + musicRig.raised * 47)
                            clip: true
                            Part { source: "../../assets/naomi/street/palm.png" }
                            x: -27; y: -83 + (1 - arm.reach) * 14
                            transform: [
                                Scale { origin.x: 27; xScale: arm.side },
                                Rotation { origin.x: 27; origin.y: 83; angle: arm.side * (43 - 24 * arm.reach - 11 * musicRig.raised) }
                            ]
                            opacity: actor.ease(arm.reach - .32, .17)
                        }
                        Item {
                            y: 47 * musicRig.raised * arm.reach
                            transform: Rotation { angle: arm.turn }
                            Part {
                                source: arm.striped ? "../../assets/naomi/street/forearm-left.png" : "../../assets/naomi/street/forearm-right.png"
                                x: (arm.striped ? 425 : 555) - arm.wrist.x
                                y: (arm.striped ? 440 : 420) - arm.wrist.y
                            }
                        }
                    }
                }
            }
        }
    }
}
