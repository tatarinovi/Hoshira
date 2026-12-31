pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

Item {
    id: line
    required property var media
    required property int pixelSize
    clip: true
    readonly property real fraction: visible ? media.lineProgress : 0
    // Keep the last glyphs until the header has finished cross-fading.
    property string content: ""
    function sync(): void {
        if (!visible) content = "";
        else if (media.currentLine) content = media.currentLine;
    }
    property var subscribed: null
    function subscribe(source: var): void {
        if (source === subscribed) return;
        if (subscribed) subscribed.captionViewers--;
        subscribed = source?.captionViewers !== undefined ? source : null;
        if (subscribed) subscribed.captionViewers++;
    }
    function updateSource(): void {
        subscribe(visible ? media : null);
        sync();
    }
    onVisibleChanged: updateSource()
    onMediaChanged: updateSource()
    Component.onCompleted: updateSource()
    Component.onDestruction: subscribe(null)
    Connections {
        target: line.media
        enabled: line.visible
        function onCurrentLineChanged(): void { line.sync(); }
    }
    onContentChanged: if (content && !Tokens.reducedMotion) entrance.restart()
    Item {
        id: strip
        height: parent.height
        width: label.implicitWidth
        readonly property real cursor: width * line.fraction
        x: width <= line.width ? (line.width - width)/2 : Tokens.reducedMotion ? 0
            : Math.max(line.width - width, Math.min(0, line.width/2 - cursor))
        NumberAnimation {
            id: entrance
            target: strip
            property: "opacity"
            from: 0.45
            to: 1
            duration: Tokens.captionFade
        }
        Text {
            height: line.height
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.PlainText
            font.family: Tokens.uiFont
            font.pixelSize: line.pixelSize
            text: line.content
            id: label
            color: Tokens.reducedMotion ? Tokens.text : Qt.alpha(Tokens.text,0.56)
        }
        Item {
            visible: !Tokens.reducedMotion
            height: parent.height
            width: strip.cursor
            clip: true
            Text {
                height: line.height
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
                font.family: Tokens.uiFont
                font.pixelSize: line.pixelSize
                text: line.content
                color: Tokens.accent
            }
        }
        Item {
            visible: !Tokens.reducedMotion && line.fraction > 0 && line.fraction < 1
            x: strip.cursor - width/2
            width: line.pixelSize * 0.9
            height: parent.height
            clip: true
            Text {
                height: line.height
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
                font.family: Tokens.uiFont
                font.pixelSize: line.pixelSize
                text: line.content
                x: -parent.x
                color: Tokens.text
            }
        }
    }
}
