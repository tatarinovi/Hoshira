pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: hair
    required property real nod
    required property real turn
    required property real follow
    required property real phase
    readonly property bool ready: crown.status === Image.Ready
        && leftOuter.status === Image.Ready && rightOuter.status === Image.Ready
        && leftInner.status === Image.Ready && rightInner.status === Image.Ready

    width: 320
    height: 270
    // Use the existing breath clock and the rig's delayed turn. A hidden
    // character needs no additional animation loop or physics timer.
    readonly property real cycle: phase % 5 * Math.PI * 2 / 5
    readonly property real lag: turn - follow
    transform: Rotation {
        origin.x: 168; origin.y: 84
        angle: 0.48 * hair.nod + 1.65 * hair.lag
    }

    component Lock: Image {
        mipmap: true
        smooth: true
    }

    // Each strand rotates about a root tucked behind the crown. The longer
    // outer strands trail the inner locks on both the glance and the return.
    Lock {
        id: leftOuter
        x: 0; y: 50
        source: "../../assets/naomi/street/hair/left-outer.png"
        transform: Rotation {
            origin.x: 73; origin.y: 19
            angle: 1.62 * Math.sin(hair.cycle - 0.82) + 0.41 * Math.sin(2 * hair.cycle - 0.28)
                + 5.2 * hair.lag
        }
    }
    Lock {
        id: rightOuter
        x: 255; y: 90
        source: "../../assets/naomi/street/hair/right-outer.png"
        transform: Rotation {
            origin.x: 19; origin.y: 46
            angle: 1.81 * Math.sin(hair.cycle - 0.65) - 0.36 * Math.sin(2 * hair.cycle + 0.32)
                + 5.9 * hair.lag
        }
    }
    Lock {
        id: leftInner
        x: 20; y: 90
        source: "../../assets/naomi/street/hair/left-inner.png"
        transform: Rotation {
            origin.x: 50; origin.y: 33
            angle: 0.93 * Math.sin(hair.cycle - 0.38) + 2.75 * hair.lag
        }
    }
    Lock {
        id: rightInner
        x: 215; y: 140
        source: "../../assets/naomi/street/hair/right-inner.png"
        transform: Rotation {
            origin.x: 50; origin.y: 30
            angle: 1.08 * Math.sin(hair.cycle - 0.25) + 3.3 * hair.lag
        }
    }
    Lock {
        id: crown
        source: "../../assets/naomi/street/hair/crown.png"
    }
}
