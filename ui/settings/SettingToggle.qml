pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "../design"

RowLayout {
    id: toggle
    required property string text
    property bool resetValue: false
    property string resetHint: resetValue ? Tr.t("settingToggle.defaultEnabled") : Tr.t("settingToggle.default")
    required property bool current
    signal edited(bool state)
    function focusControl(): void { action.forceActiveFocus(Qt.TabFocusReason); }
    opacity: enabled ? 1 : 0.55
    Layout.fillWidth: true
    spacing: 12
    T.AbstractButton {
        id: action
        Layout.fillWidth: true
        implicitHeight: Math.max(Tokens.expressive ? 48 : 40, caption.implicitHeight + 12)
        focusPolicy: Qt.StrongFocus
        hoverEnabled: true
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Accessible.name: toggle.text
        Accessible.role: Accessible.CheckBox
        Accessible.checked: toggle.current
        onClicked: toggle.edited(!toggle.current)
        background: Rectangle {
            radius: Tokens.radius
            color: Tokens.expressive ? (action.hovered ? Tokens.surfaceHighest : Tokens.surfaceHigh)
                : action.hovered ? Tokens.surface : "transparent"
            border.width: action.visualFocus ? 1 : 0
            border.color: Tokens.accent
        }
        contentItem: RowLayout {
            PageText {
                id: caption
                text: toggle.text
                color: Tokens.text
                font.pixelSize: Tokens.body
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            Rectangle {
                id: track
                implicitWidth: Tokens.expressive ? 50 : 42
                implicitHeight: Tokens.expressive ? 30 : 24
                radius: Tokens.expressive ? Tokens.corner(15) : Tokens.radius
                border.width: Tokens.expressive && !toggle.current ? 2 : 0
                border.color: Tokens.outline
                color: toggle.current ? Tokens.accent : Tokens.expressive ? Tokens.surfaceHighest : Tokens.track
                Behavior on color { ColorAnimation { duration: Tokens.fade } }
                Rectangle {
                    property real center: toggle.current ? track.width - track.height/2 : track.height/2
                    x: center - width/2
                    y: (track.height - height)/2
                    width: !Tokens.expressive ? 18 : action.down ? 26 : toggle.current ? 22 : 16
                    height: width
                    radius: width/2
                    color: toggle.current ? Tokens.accentInk : Tokens.expressive ? Tokens.outline : Tokens.text
                    Behavior on center { NumberAnimation { duration: Tokens.fade } }
                    Behavior on width {
                        enabled: Tokens.expressive && !Tokens.reducedMotion
                        SpringAnimation { spring: 6; damping: 0.5; epsilon: 0.1 }
                    }
                    Glyph {
                        anchors.centerIn: parent
                        visible: Tokens.expressive && toggle.current
                        kind: "check"
                        size: 16
                        ink: Tokens.accent
                    }
                }
            }
        }
    }
    ResetButton {
        field: toggle.text
        hint: toggle.resetHint
        enabled: toggle.current !== toggle.resetValue
        onClicked: toggle.edited(toggle.resetValue)
    }
}
