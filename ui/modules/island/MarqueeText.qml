// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
import QtQuick
import "../../design"

Item {
    id: root
    property string text: ""
    property alias font: label.font
    property color ink: Tokens.muted
    property bool active: true
    property bool centered: false
    readonly property bool scrolling: active && visible && !Tokens.reducedMotion && label.implicitWidth > width && width > 0
    readonly property real stride: label.implicitWidth + 32
    property int offset: 0
    clip: true
    Accessible.name: text
    function reset(): void {
        movement.stop();
        offset = 0;
        if (scrolling) {
            movement.interval = 1000;
            movement.start();
        }
    }
    onWidthChanged: Qt.callLater(reset)
    onTextChanged: Qt.callLater(reset)
    onScrollingChanged: reset()
    Text {
        id: label
        x: root.centered && implicitWidth <= root.width ? (root.width - implicitWidth) / 2 : -root.offset
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        text: root.text
        color: root.ink
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
    }
    Text {
        x: label.x + root.stride
        height: parent.height
        visible: root.scrolling
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        text: root.text
        font: label.font
        color: label.color
    }
    // Advance a logical pixel at a time instead of redrawing at display refresh rate.
    Timer {
        id: movement
        repeat: true
        onTriggered: {
            if (root.offset + 1 >= root.stride)
                root.reset();
            else {
                interval = 50;
                root.offset++;
            }
        }
    }
}
