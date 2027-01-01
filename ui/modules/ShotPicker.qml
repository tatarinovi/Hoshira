pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"

// Sample the frozen source at 1:1. Only the small grid is enlarged on screen.
FocusScope {
    id: tool
    objectName: "shotPicker"
    required property Image frame
    required property rect imageBounds
    required property rect viewport
    required property bool canApply
    signal back()
    signal copied()
    signal applyAccent(string hex)
    property int px: 0
    property int py: 0
    property bool confirming: false
    property string pending: ""
    property string hex: ""
    property string rgb: ""
    readonly property int wide: frame.sourceSize.width
    readonly property int high: frame.sourceSize.height
    readonly property real cx: imageBounds.x + (px + 0.5) * imageBounds.width / Math.max(1, wide)
    readonly property real cy: imageBounds.y + (py + 0.5) * imageBounds.height / Math.max(1, high)

    function move(x: int, y: int): void {
        if (confirming || frame.status !== Image.Ready) return;
        px = Math.max(0, Math.min(wide - 1, x));
        py = Math.max(0, Math.min(high - 1, y));
        tile.requestPaint();
    }
    function pointAt(x: real, y: real): void {
        move(Math.floor((x-imageBounds.x) * wide / imageBounds.width), Math.floor((y-imageBounds.y) * high / imageBounds.height));
    }
    function take(kind: string): void {
        if (frame.status !== Image.Ready || pending) return;
        pending = kind;
        tile.requestPaint();
    }
    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: event => {
        const k = event.key;
        if (k === Qt.Key_Escape) {
            if (confirming) confirming = false;
            else back();
        } else if (!confirming) {
            if (k === Qt.Key_Left) move(px-1, py);
            if (k === Qt.Key_Right) move(px+1, py);
            if (k === Qt.Key_Up) move(px, py-1);
            if (k === Qt.Key_Down) move(px, py+1);
            if (k === Qt.Key_Return || k === Qt.Key_Enter) take(event.modifiers & Qt.ShiftModifier ? "rgb" : "hex");
            if (canApply && (k === Qt.Key_A || event.text.toLowerCase() === "ф")) take("accent");
        }
        event.accepted = true;
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: tool.confirming ? Qt.ArrowCursor : Qt.CrossCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        onPositionChanged: event => tool.pointAt(event.x, event.y)
        onClicked: event => {
            if (tool.confirming) tool.confirming = false;
            else if (event.button === Qt.RightButton) tool.back();
            else {
                tool.pointAt(event.x, event.y);
                tool.take(event.modifiers & Qt.ShiftModifier ? "rgb" : "hex");
            }
        }
    }
    PopupSurface {
        width: Math.min(358, tool.width-16)
        height: 138
        x: Math.max(tool.viewport.x+8, Math.min(tool.viewport.right-width-8, tool.cx+width+30 < tool.viewport.right ? tool.cx+20 : tool.cx-width-20))
        y: Math.max(tool.viewport.y+8, Math.min(tool.viewport.bottom-height-8,tool.cy-height/2))
        Item {
            x: 12; y: 15; width: 108; height: 108
            Canvas {
                id: tile
                // Qt scales the canvas backing image by DPR. Cancel that scale before reading raw pixels.
                readonly property real ratio: Screen.devicePixelRatio
                property bool initialized: false
                width: 9/ratio; height: 9/ratio
                scale: 12*ratio
                transformOrigin: Item.TopLeft
                smooth: false
                onPaint: {
                    if (tool.frame.status !== Image.Ready) return;
                    const c = getContext("2d");
                    const x = tool.px, y = tool.py;
                    const left = Math.max(0, x-4), top = Math.max(0,y-4);
                    const w = Math.min(tool.wide, x+5)-left, h = Math.min(tool.high,y+5)-top;
                    c.reset();
                    c.scale(1/ratio,1/ratio);
                    c.drawImage(tool.frame,left,top,w,h,left-x+4,top-y+4,w,h);

                    const pixel = c.getImageData(0,0,9,9).data;
                    const center = (4*9 + 4) * 4;
                    // Wait for the canvas backing store on the first frame.
                    if (!initialized && !pixel[center+3]) {
                        initialized = true;
                        Qt.callLater(tile.requestPaint);
                        return;
                    }
                    initialized = true;
                    const values = [pixel[center], pixel[center+1], pixel[center+2]];
                    tool.hex = "#" + values.map(n => ("0"+n.toString(16)).slice(-2)).join("").toUpperCase();
                    tool.rgb = "rgb(" + values.join(", ") + ")";
                    const kind = tool.pending;
                    tool.pending = "";
                    if (kind === "accent") tool.confirming = true;
                    else if (kind) {
                        Quickshell.clipboardText = kind === "rgb" ? tool.rgb : tool.hex;
                        Qt.callLater(tool.copied);
                    }
                }
            }
            Repeater {
                model: 9
                delegate: Item {
                    required property int index
                    Rectangle { x: parent.index*12; height: 108; width: 1; color: "#45000000" }
                    Rectangle { y: parent.index*12; width: 108; height: 1; color: "#45000000" }
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 14; height: 14; color: "transparent"
                border.color: "black"
                Rectangle { anchors.fill: parent; anchors.margins: 1; color: "transparent"; border.color: "white" }
            }
        }
        ColumnLayout {
            x: 134; width: parent.width-144
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            RowLayout {
                Rectangle { implicitWidth: 18; implicitHeight: 18; radius: 5; color: tool.hex || "transparent" }
                Text { text: tool.hex; color: Tokens.text; font.family: Tokens.numberFont; font.pixelSize: Tokens.subtitle }
            }
            Text { text: tool.rgb; color: Tokens.text; font.family: Tokens.numberFont; font.pixelSize: Tokens.body }
            Text {
                Layout.fillWidth: true
                text: Tr.t("shotPicker.hexShiftRgbArrows1") + (tool.canApply ? Tr.t("shotPicker.aChooseAccent") : "")
                color: Tokens.muted
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.caption
                wrapMode: Text.Wrap
            }
        }
    }
    PopupSurface {
        visible: tool.confirming
        anchors.centerIn: parent
        width: Math.min(tool.width-20, 398)
        height: content.implicitHeight+28
        MouseArea { anchors.fill: parent }
        ColumnLayout {
            id: content
            width: parent.width-32
            anchors.centerIn: parent
            spacing: 12
            RowLayout {
                Rectangle { implicitWidth: 22; implicitHeight: 22; radius: 5; color: tool.hex || "transparent" }
                Text { text: Tr.t("common.accentPrefix") + tool.hex; font.family: Tokens.headingFont; font.pixelSize: Tokens.subtitle; color: Tokens.text }
            }
            Text {
                Layout.fillWidth: true
                text: Tr.t("shotPicker.colorManualWallpaperTint")
                wrapMode: Text.Wrap
                color: Tokens.text; font.family: Tokens.uiFont; font.pixelSize: Tokens.body
            }
            RowLayout {
                Item { Layout.fillWidth: true }
                ActionButton { text: Tr.t("common.cancel"); onClicked: tool.confirming = false }
                ActionButton {
                    objectName: "applyShotAccent"
                    text: Tr.t("common.apply")
                    selected: true
                    enabled: tool.canApply
                    onClicked: tool.applyAccent(tool.hex)
                }
            }
        }
    }
}
