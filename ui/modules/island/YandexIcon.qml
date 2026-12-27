import QtQuick
import QtQuick.Shapes
import "../../design"

Item {
    id: icon
    required property string kind
    property int size: 18
    property color ink: Tokens.text
    implicitWidth: size
    implicitHeight: size
    readonly property bool solid: ["play", "pause", "previousTrack", "nextTrack"].includes(kind)
    readonly property string path: {
        switch (kind) {
        case "share": return "M8.5 10.5 15.5 6.5 M8.5 13.5 15.5 17.5 M9 12a3 3 0 1 1-6 0a3 3 0 1 1 6 0 M21 5a3 3 0 1 1-6 0a3 3 0 1 1 6 0 M21 19a3 3 0 1 1-6 0a3 3 0 1 1 6 0";
        case "check": return "M4 12.5 9.2 17.7Q10 18.5 10.8 17.7L20 6.5";
        case "heart": return "M12 20.5C10.7 20.5 2.5 14.8 2.5 9.2C2.5 4 8.6 2 12 6.4C15.4 2 21.5 4 21.5 9.2C21.5 14.8 13.3 20.5 12 20.5Z";
        case "back": return "M19.5 12H5M11.5 5.5 5.7 11Q4.7 12 5.7 13L11.5 18.5";
        case "next": return "M9 6 14 11Q15 12 14 13L9 18";
        case "play": return "M5 6C5 3.6 7.1 2.6 9.1 3.8L19.6 10C21.3 11 21.3 13 19.6 14L9.1 20.2C7.1 21.4 5 20.4 5 18Z";
        case "pause": return "M5 6.5a2.5 2.5 0 0 1 5 0v11a2.5 2.5 0 0 1-5 0Z M14 6.5a2.5 2.5 0 0 1 5 0v11a2.5 2.5 0 0 1-5 0Z";
        case "previousTrack": return "M3 5.5a1.5 1.5 0 0 1 3 0v13a1.5 1.5 0 0 1-3 0Z M21 6C21 4 19.4 3.4 17.8 4.5L9 10.3Q6.6 12 9 13.7L17.8 19.5C19.4 20.6 21 20 21 18Z";
        case "nextTrack": return "M21 5.5a1.5 1.5 0 0 0-3 0v13a1.5 1.5 0 0 0 3 0Z M3 6C3 4 4.6 3.4 6.2 4.5L15 10.3Q17.4 12 15 13.7L6.2 19.5C4.6 20.6 3 20 3 18Z";
        case "queue": return "M4 5.5H20M4 12H20M4 18.5H14";
        case "search": return "M17 10A7 7 0 1 1 3 10A7 7 0 1 1 17 10 M15 15 21 21";
        case "close": return "M6 6 18 18 M6 18 18 6";
        case "settings": return "M3 7H6 M12 7H21 M3 17H12 M18 17H21 M12 7a3 3 0 1 1-6 0a3 3 0 1 1 6 0 M18 17a3 3 0 1 1-6 0a3 3 0 1 1 6 0";
        case "pin": return "M5 7Q5 3 9 3H15Q19 3 19 7V19Q19 22 16.7 20.5L13.1 18Q12 17.2 10.9 18L7.3 20.5Q5 22 5 19Z";
        case "discover": return "M21.5 12a9.5 9.5 0 1 1-19 0a9.5 9.5 0 1 1 19 0 M16.5 7.5 14 14 7.5 16.5 10 10Z";
        case "playlist": return "M3 5H19M3 11H10M3 17H7M17 17V11Q17 10 18 10H21 M17 17a3 3 0 1 1-6 0a3 3 0 1 1 6 0";
        default: return "M9 18V6L21 3V15 M9 18a3 3 0 1 1-6 0a3 3 0 1 1 6 0 M21 15a3 3 0 1 1-6 0a3 3 0 1 1 6 0";
        }
    }
    Shape {
        anchors.centerIn: parent
        width: 24
        height: 24
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true
        scale: Math.min(icon.width, icon.height, icon.size) / 24
        ShapePath {
            strokeColor: icon.solid ? "transparent" : icon.ink
            fillColor: icon.solid ? icon.ink : "transparent"
            strokeWidth: icon.size >= 24 ? 1.7 : 2
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.path }
        }
    }
}
