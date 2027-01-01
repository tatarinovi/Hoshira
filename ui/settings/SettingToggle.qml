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
        implicitHeight: Math.max(40, caption.implicitHeight + 12)
        focusPolicy: Qt.StrongFocus
        hoverEnabled: true
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Accessible.name: toggle.text
        Accessible.role: Accessible.CheckBox
        Accessible.checked: toggle.current
        onClicked: toggle.edited(!toggle.current)
        background: Rectangle {
            radius: Tokens.radius
            color: action.hovered ? Tokens.surface : "transparent"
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
                implicitWidth: 42
                implicitHeight: 24
                radius: Tokens.radius
                color: toggle.current ? Tokens.accent : Tokens.track
                Behavior on color { ColorAnimation { duration: Tokens.fade } }
                Rectangle {
                    x: toggle.current ? 21 : 3
                    y: 3
                    width: 18
                    height: 18
                    radius: 9
                    color: toggle.current ? Tokens.accentInk : Tokens.text
                    Behavior on x { NumberAnimation { duration: Tokens.fade } }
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
