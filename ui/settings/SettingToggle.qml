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
    opacity: enabled || Tokens.expressive ? 1 : 0.55
    Layout.fillWidth: true
    T.AbstractButton {
        id: action
        Layout.fillWidth: true
        implicitHeight: Math.max(Tokens.expressive ? 48 : 40, caption.implicitHeight + 12)
        horizontalPadding: Tokens.expressive ? 12 : 0
        focusPolicy: Qt.StrongFocus
        hoverEnabled: true
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Accessible.name: toggle.text
        Accessible.role: Accessible.CheckBox
        Accessible.checkable: true
        Accessible.checked: toggle.current
        onClicked: toggle.edited(!toggle.current)
        background: Rectangle {
            radius: Tokens.radius
            color: Tokens.expressive ? (action.hovered ? Tokens.surfaceHighest : Tokens.surfaceHigh)
                : action.hovered ? Tokens.surface : "transparent"
            border.width: action.visualFocus ? (Tokens.expressive ? 2 : 1) : 0
            border.color: Tokens.accent
        }
        contentItem: RowLayout {
            spacing: 12
            PageText {
                id: caption
                text: toggle.text
                color: Tokens.expressive && !toggle.enabled ? Qt.alpha(Tokens.text, .38) : Tokens.text
                font.pixelSize: Tokens.expressive ? MaterialType.bodyLarge.pixelSize : Tokens.body
                font.letterSpacing: Tokens.expressive ? MaterialType.bodyLarge.letterSpacing : 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            ResetButton {
                field: toggle.text
                hint: toggle.resetHint
                enabled: toggle.current !== toggle.resetValue
                onClicked: toggle.edited(toggle.resetValue)
            }
            QuickSwitch.Track {
                settingsRow: true
                checked: toggle.current
                pressed: action.down
                hovered: action.hovered
                focused: action.visualFocus
            }
        }
    }
}
