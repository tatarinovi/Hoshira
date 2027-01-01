pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../design"

ComboBox {
    id: picker
    implicitHeight: 40
    implicitWidth: 144
    Layout.fillWidth: true
    Layout.minimumWidth: 0
    leftPadding: 12
    rightPadding: 28
    font.family: Tokens.numberFont
    font.pixelSize: Tokens.body
    contentItem: PageText { text: picker.displayText || Tr.t("common.auto"); font: picker.font; color: Tokens.text }
    indicator: Glyph { kind: "down"; size: 18; ink: Tokens.muted; x: picker.width - 22; anchors.verticalCenter: parent.verticalCenter }
    background: Rectangle {
        radius: Tokens.radius
        color: picker.hovered ? Tokens.hover : Tokens.surface
        border.color: picker.visualFocus ? Tokens.accent : "transparent"
    }
    delegate: ItemDelegate {
        id: option
        required property string modelData
        required property int index
        width: picker.width - 8
        height: 36
        contentItem: PageText { text: option.modelData; font: picker.font; color: Tokens.text }
        background: Rectangle {
            radius: Tokens.corner(Tokens.gap)
            color: option.index === picker.highlightedIndex ? Tokens.panelSelection : "transparent"
        }
    }
    popup: Popup {
        y: picker.height + 4
        width: picker.width
        implicitHeight: Math.min(224, rows.contentHeight + 8)
        padding: 4
        margins: 8
        contentItem: ListView {
            id: rows
            clip: true
            model: picker.delegateModel
            currentIndex: picker.highlightedIndex
            ScrollBar.vertical: ScrollBar {}
        }
        background: PopupSurface {}
        enter:Transition {NumberAnimation {property:"opacity";from:0;to:1;duration:Tokens.fade}}
    }
}
