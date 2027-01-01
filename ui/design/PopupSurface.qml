import QtQuick

Rectangle {
    radius: Tokens.corner(18)
    color: Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.tint,0.97)
    border.width: Tokens.expressive ? 0 : 1
    border.color: Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.accent,0.16)
}
