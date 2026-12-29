pragma ComponentBehavior: Bound
import QtQuick

// Static view for garment cards and the Qt software backend.
Item {
    id: look
    required property string garment
    property bool portrait: false
    property bool ears: true
    property bool headphones: false
    property bool listening: false
    readonly property url assets: Qt.resolvedUrl("../../assets/naomi/modular/")
    readonly property bool base: garment === "base"
    readonly property bool iris: garment === "iris"
    readonly property int status: catEars.loaded && body.loaded && support.loaded && hands.loaded
        && accessory.loaded && lining.loaded && shirt.loaded && outer.loaded ? Image.Ready : Image.Loading
    readonly property url source: base ? body.source : shirt.source
    readonly property int rows: portrait ? 576 : 1044
    component Layer: Image {
        anchors.fill: parent
        sourceClipRect: Qt.rect(0, 0, 420, look.rows)
        readonly property bool loaded: source.toString() === "" || status === Image.Ready
        asynchronous: true
        mipmap: true
        Accessible.ignored: true
    }
    Item {
        width: height * 420 / look.rows
        height: Math.min(look.height, look.width * look.rows / 420)
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        visible: look.status === Image.Ready
        Layer {
            id: catEars
            objectName: "naomi-ears"
            visible: look.ears
            source: look.assets + "ears.png"
        }
        Layer { id: lining; source: look.iris ? look.assets + "lining.png" : "" }
        Layer { id: body; source: look.assets + "base.png" }
        Layer { id: shirt; source: look.base ? "" : look.assets + look.garment + ".png" }
        Layer { id: support; source: look.iris ? "" : look.assets + (look.base ? "feet.png" : "cargo.png") }
        Layer { id: hands; source: look.assets + "hands.png" }
        Layer { id: outer; source: look.base ? "" : look.assets + (look.iris ? "sleeves.png" : "bracelet.png") }
        Layer {
            id: accessory
            source: look.headphones ? look.assets + (look.listening ? "listening.png" : "headphones.png") : ""
        }
    }
}
