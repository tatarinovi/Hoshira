pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

ToolTip {
    id: tip
    required property bool showing
    visible: showing && !!text && !!parent?.visible
    delay:450
    timeout:6000
    margins:8
    padding:9
    horizontalPadding:13
    popupType: Popup.Window
    implicitWidth: Math.min(350, label.implicitWidth+horizontalPadding*2)
    contentItem:Text {
        id:label
        text:tip.text
        textFormat:Text.PlainText
        font.family:Tokens.uiFont
        font.pixelSize:Tokens.label
        color:Tokens.expressive ? Tokens.inverseInk : Tokens.text
        wrapMode:Text.Wrap
        maximumLineCount:5
        elide:Text.ElideRight
    }
    background: PopupSurface {
        radius: Tokens.expressive ? Tokens.corner(8) : Tokens.radius
        color: Tokens.expressive ? Tokens.inverseSurface : Qt.alpha(Tokens.tint, 0.97)
        border.width: Tokens.expressive ? 0 : 1
    }
    enter:Transition {NumberAnimation {property:"opacity";from:0;to:1;duration:Tokens.expressive ? Math.round(Tokens.hintMotion * 1.25) : Tokens.hintMotion}}
    exit:Transition {NumberAnimation {property:"opacity";from:1;to:0;duration:Tokens.expressive ? Math.round(Tokens.hintMotion * 1.25) : Tokens.hintMotion}}
}
