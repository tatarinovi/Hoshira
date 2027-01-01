import QtQuick
import "../design"

Text {
    property bool heading: false
    property var typeStyle: heading ? MaterialType.titleMedium : MaterialType.bodyMedium
    color: heading ? Tokens.text : Tokens.muted
    font.family: Tokens.expressive ? typeStyle.family : heading ? Tokens.headingFont : Tokens.uiFont
    font.weight: Tokens.expressive ? typeStyle.weight : heading ? Font.DemiBold : Font.Normal
    font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : heading ? Tokens.subtitle : Tokens.label
    font.letterSpacing: Tokens.expressive ? typeStyle.letterSpacing : 0
    lineHeightMode: Tokens.expressive ? Text.FixedHeight : Text.ProportionalHeight
    // Some pages supply a custom font size. Keep their text from overlapping.
    lineHeight: Tokens.expressive ? typeStyle.lineHeight + font.pixelSize - typeStyle.pixelSize : 1
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
