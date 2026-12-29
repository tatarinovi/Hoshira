pragma ComponentBehavior: Bound
import QtQuick

// Brief impulses into the existing rig. Its stroke controller owns the decay.
QtObject {
    id: feedback
    required property string state
    required property bool enabled
    required property var stroke
    function play(): void {
        if (!enabled || !stroke || stroke.inside || stroke.energy > 0) return;
        switch (state) {
        case "Listening": stroke.attention = 0.6; break;
        case "Thinking": stroke.brow = 0.55; stroke.nod = 2; break;
        case "Responding": stroke.smile = 0.55; break;
        case "Happy": stroke.smile = 1; stroke.warmth = 0.85; stroke.close = 0.48; break;
        case "Surprised": stroke.attention = 1; stroke.brow = 1; stroke.nod = -3; break;
        case "Sad":
        case "Error": stroke.nod = 4; stroke.ears = 0.7; stroke.close = 0.5; break;
        }
    }
    onStateChanged: play()
}
