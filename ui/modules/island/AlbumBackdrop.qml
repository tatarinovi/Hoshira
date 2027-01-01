// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import QtQuick.Effects

CardBackdrop {
    id: root
    property url source
    fill: Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.hover, 0.35)
    flat: Tokens.expressive
    readonly property bool ready: artwork.ready

    // Blur an oversized image first. Clip the complete dimmed composition once,
    // so blur sampling never reads transparent pixels along the card contour.
    Item {
        anchors.fill: parent
        visible: root.ready && !root.direct
        AlbumArt {
            id: artwork
            anchors.fill: parent
            anchors.margins: -48
            requestedSource: root.flat ? "" : root.source
            visible: false
        }
        MultiEffect {
            anchors.fill: artwork
            source: artwork
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 32
            blur: 1
        }
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Tokens.panel, 0.68)
        }
    }
}
