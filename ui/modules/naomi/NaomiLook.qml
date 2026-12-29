pragma ComponentBehavior: Bound
import QtQuick

// Static view for garment cards and the Qt software backend. Each option
// changes only garment layers.
Item {
    id: look
    required property string garment
    property bool portrait: false
    readonly property url assets: Qt.resolvedUrl("../../assets/naomi/modular/")
    readonly property bool base: garment === "base"
    readonly property int status: body.status === Image.Ready && support.status === Image.Ready
        && (base || shirt.status === Image.Ready) ? Image.Ready : Image.Loading
    readonly property url source: base ? body.source : shirt.source
    readonly property int rows: portrait ? 560 : 1020
    component Layer: Image {
        anchors.fill: parent
        sourceClipRect: Qt.rect(0, 0, 420, look.rows)
        asynchronous: true
        mipmap: true
        Accessible.ignored: true
    }
    Item {
        width: height * 420 / look.rows
        height: Math.min(look.height, look.width * look.rows / 420)
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        visible: look.status === Image.Ready
        Layer { id: body; source: look.assets + "base.png" }
        Layer { id: shirt; source: look.base ? "" : look.assets + look.garment + ".png" }
        Layer { id: support; source: look.assets + (look.base ? "feet.png" : "cargo.png") }
    }
}
