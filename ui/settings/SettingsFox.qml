import QtQuick
import "../modules/island"

Fox {
    active: false
    media: QtObject {
        readonly property int cpu: 0
        readonly property bool playing: false
        readonly property bool monitoring: false
        readonly property real energy: 0
        signal beat(real strength)
    }
}
