pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"

PanelWindow { // qmllint disable uncreatable-type
    id: notice
    property string message:""
    function clear():void {hide.stop();}
    function present(value:string):void {
        message=value;
        hide.restart();
    }
    Timer {id:hide;interval:2300}
    visible:body.opacity>0 || hide.running
    color:"transparent"
    implicitWidth:Math.min(460,label.implicitWidth+74)
    implicitHeight:64
    anchors.bottom:true
    exclusionMode:ExclusionMode.Normal
    WlrLayershell.namespace:"sorae-feedback"
    WlrLayershell.layer:WlrLayer.Overlay
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
    mask:Region {}
    Rectangle {
        id:body
        anchors.fill:parent;anchors.margins:6
        color:Qt.alpha(Tokens.tint,0.94)
        radius:Tokens.radius+6
        opacity:hide.running?1:0
        Behavior on opacity {NumberAnimation {duration:Tokens.fade}}
        transform:Translate {y:Tokens.reducedMotion ? 0 : (1-body.opacity)*6}
        Glyph {anchors.left:parent.left;anchors.leftMargin:14;anchors.verticalCenter:parent.verticalCenter;kind:"check";ink:Tokens.accent}
        Text {
            id:label
            anchors.left:parent.left;anchors.right:parent.right;anchors.leftMargin:44;anchors.rightMargin:12;anchors.verticalCenter:parent.verticalCenter
            text:notice.message;color:Tokens.text;font.family:Tokens.uiFont;font.pixelSize:Tokens.body
            textFormat:Text.PlainText;elide:Text.ElideMiddle
        }
    }
}
