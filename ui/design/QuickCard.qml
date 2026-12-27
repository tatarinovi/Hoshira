pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    property bool highlighted: false
    property bool hovered: false
    Layout.fillWidth: true
    implicitHeight: 44 + Tokens.delta
    radius: Tokens.radius
    color: highlighted ? Tokens.panelSelection : Qt.alpha(Tokens.text, hovered ? 0.12 : 0.065)
    Behavior on color { ColorAnimation { duration: Tokens.fade } }
}
