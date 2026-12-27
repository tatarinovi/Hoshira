import QtQuick
import "../../design"

Glyph {
    required property string name
    kind: {
        switch (name) {
        case "prev": return "previousTrack";
        case "next": return "nextTrack";
        case "chevronUp": return "up";
        case "chevronDown": return "down";
        default: return name;
        }
    }
}
