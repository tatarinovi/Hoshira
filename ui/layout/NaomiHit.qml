import Quickshell
import "../modules/naomi"

Region {
    required property LeanFigure figure
    readonly property real sw: figure?.width ?? 0
    readonly property real sh: figure?.height ?? 0
    required property real from
    required property real a
    required property real b
    required property real top
    required property real span
    required property real tall
    readonly property real center: figure ? figure.blendPose(from, a, b) : from
    x: Math.round(sw * (center - span / 2))
    y: Math.round(sh * top)
    width: Math.round(sw * span)
    height: Math.round(sh * tall)
    radius: Math.round(Math.min(width, height) * 0.36)
}
