pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"

GlassWindow {
    id: notice
    property string message:""
    property string actionText: ""
    signal activated()
    function clear():void {hide.stop();}
    function present(value:string, action = ""):void {
        actionText=action;
        message=value;
        hide.restart();
    }
    Timer {id:hide;interval:notice.actionText ? 10000 : 2300}
    requestedVisible:body.opacity>0 || hide.running
    color:"transparent"
    implicitWidth:Math.min(560,label.implicitWidth+74+(button.visible ? button.width+10 : 0))
    implicitHeight:notice.actionText ? 72 : 64
    anchors.bottom:true
    exclusionMode:ExclusionMode.Normal
    normalNamespace:"hoshira-feedback"
    liquidRegion: Region {
        x: Math.round(body.x)
        y: Math.round(body.y + movement.y)
        width: Math.round(body.width)
        height: Math.round(body.height)
        radius: body.radius
    }
    WlrLayershell.layer:WlrLayer.Overlay
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
    mask:Region { item: button.visible && hide.running ? button : null }
    Rectangle {
        id:body
        anchors.fill:parent;anchors.margins:6
        color: Tokens.liquidGlass ? "transparent" : Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.tint, 0.94)
        radius: Tokens.corner(18)
        opacity:hide.running?1:0
        Behavior on opacity {NumberAnimation {duration:Tokens.fade}}
        transform:Translate {id:movement; y:Tokens.reducedMotion ? 0 : (1-body.opacity)*6}
        Glyph {anchors.left:parent.left;anchors.leftMargin:14;anchors.verticalCenter:parent.verticalCenter;kind:"check";ink:Tokens.accent}
        ActionButton {
            id:button
            visible:!!notice.actionText
            text:notice.actionText
            selected:true
            anchors.right:parent.right
            anchors.rightMargin:10
            anchors.verticalCenter:parent.verticalCenter
            onClicked:{notice.clear();notice.activated();}
        }
        Text {
            id:label
            anchors.left:parent.left;anchors.right:button.visible ? button.left : parent.right;anchors.leftMargin:44;anchors.rightMargin:12;anchors.verticalCenter:parent.verticalCenter
            text:notice.message;color:Tokens.text;font.family:Tokens.uiFont;font.pixelSize:Tokens.body
            textFormat:Text.PlainText;elide:Text.ElideMiddle
            wrapMode:Text.Wrap;maximumLineCount:2
        }
    }
}
