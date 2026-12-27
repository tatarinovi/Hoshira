import QtQuick
import "../design"

Text {
    property bool heading: false
    color: heading ? Tokens.text : Tokens.muted
    font.family: heading ? Tokens.headingFont : Tokens.uiFont
    font.weight: heading ? Font.DemiBold : Font.Normal
    font.pixelSize: heading ? Tokens.subtitle : Tokens.label
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
