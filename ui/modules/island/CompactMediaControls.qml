// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import "../../design"
import QtQuick.Controls

Glass {
    id: root
    objectName: "compactMediaIsland"
    property var player: null
    property real position: player && typeof player.position === "number" ? player.position : 0
    readonly property real trackProgress: visible && player && player.lengthSupported !== false && player.positionSupported !== false && isFinite(Number(player.length)) && player.length > 0 && isFinite(position) ? Math.max(0, Math.min(1, position / player.length)) : 0
    property bool showing: false
    property real reveal: showing ? 1 : 0
    implicitWidth: 116
    implicitHeight: Tokens.islandHeight
    width: implicitWidth
    height: implicitHeight
    radius: Math.min(height / 2, Tokens.corner(height / 2))
    antialiasing: true
    visible: reveal > 0.001
    enabled: showing
    opacity: reveal
    Behavior on reveal {
        NumberAnimation {
            duration: Tokens.reducedMotion ? 0 : Tokens.captionMotion
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.23, 1, 0.32, 1, 1, 1]
        }
    }
    Canvas {
        id: progress

        objectName: "compactMediaProgress"
        visible: !root.joinedEdge
        readonly property real corner: root.radius
        onCornerChanged: if (visible) requestPaint()
        anchors.fill: parent
        readonly property real amount: width > 0 ? Math.round(root.trackProgress * width) / width : 0
        property color wash: Qt.alpha(Tokens.accent, 0.055)
        property color ink: Qt.alpha(Tokens.accent, 0.8)
        onVisibleChanged: if (visible) requestPaint()
        onAmountChanged: if (visible) requestPaint()
        onWashChanged: if (visible) requestPaint()
        onInkChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            if (!visible) return;
            const c = getContext("2d");
            c.reset();
            if (width <= 0 || height <= 0 || amount <= 0)
                return;
            const radius = Math.min(corner, width / 2, height / 2);
            c.beginPath();
            c.roundedRect(0, 0, width, height, radius, radius);
            c.clip();
            c.fillStyle = wash;
            c.fillRect(0, 0, width * amount, height);
            // One clipping edge keeps the wash and the progress stroke in sync.
            c.beginPath();
            c.rect(0, 0, width * amount, height);
            c.clip();
            c.strokeStyle = ink;
            c.lineWidth = 3;
            c.lineCap = "butt";
            c.beginPath();
            const inner = Math.max(0, radius - 1.5);
            c.roundedRect(1.5, 1.5, width - 3, height - 3, inner, inner);
            c.stroke();
        }
    }
    // Follow the open contour from left to right. Offset the stroke into
    // the surface: the concave shoulders grow and the convex corners shrink.
    Canvas {
        id: outline
        objectName: "attachedMediaProgress"
        visible: root.joinedEdge !== 0 && root.trackProgress > 0
        readonly property real shoulder: root.flare
        readonly property real bend: Math.max(1, root.radius)
        readonly property bool flipped: root.joinedEdge < 0
        readonly property real side: height - shoulder - bend
        readonly property real straight: root.width - 2 * bend
        readonly property real lengthPx: Math.PI * (shoulder + bend) + 2 * side + straight
        readonly property real amount: Math.round(root.trackProgress * lengthPx * 2) / 2
        readonly property color ink: progress.ink
        x: -shoulder
        width: root.width + 2 * shoulder
        height: root.height
        antialiasing: true
        onVisibleChanged: if (visible) requestPaint()
        onAmountChanged: if (visible) requestPaint()
        onInkChanged: if (visible) requestPaint()
        onFlippedChanged: if (visible) requestPaint()
        onBendChanged: if (visible) requestPaint()
        onShoulderChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            if (!visible) return;
            const c = getContext("2d");
            c.reset();
            if (flipped) {
                c.translate(0, height);
                c.scale(1, -1);
            }
            let remaining = amount;
            function turn(cx, cy, radius, start, direction) {
                if (remaining <= 0 || radius <= 0) return;
                const angle = Math.min(Math.PI / 2, remaining / radius);
                c.arc(cx, cy, radius, start, start + direction * angle, direction < 0);
                remaining -= radius * angle;
            }
            function line(x, y, dx, dy, distance) {
                if (remaining <= 0) return;
                const n = Math.min(remaining, distance);
                c.lineTo(x + dx * n, y + dy * n);
                remaining -= n;
            }
            const left = shoulder + 1;
            const cornerX = shoulder + bend;
            const cornerY = height - bend;
            c.beginPath();
            c.moveTo(0, -1);
            turn(0, shoulder, left, -Math.PI / 2, 1);
            line(left, shoulder, 0, 1, side);
            turn(cornerX, cornerY, bend - 1, Math.PI, -1);
            line(cornerX, height - 1, 1, 0, straight);
            turn(width - cornerX, cornerY, bend - 1, Math.PI / 2, -1);
            line(width - left, cornerY, 0, -1, side);
            turn(width, shoulder, left, Math.PI, 1);
            c.strokeStyle = ink;
            c.lineWidth = 2;
            c.lineCap = "round";
            c.stroke();
        }
    }
    Row {
        anchors.centerIn: parent
        Repeater {
            model: ["prev", "toggle", "next"]
            delegate: AbstractButton {
                id: control
                HoverHandler { enabled: control.enabled; cursorShape: Qt.PointingHandCursor }
                required property string modelData
                objectName: "compactMedia_" + modelData
                width: 32
                height: 36
                focusPolicy: Qt.StrongFocus
                hoverEnabled: true
                Accessible.name: modelData === "prev" ? Tr.t("common.previousTrack") : modelData === "next" ? Tr.t("common.nextTrack") : root.player && root.player.isPlaying ? Tr.t("common.pauseAction") : Tr.t("common.play")
                enabled: !!root.player && (modelData === "prev" ? root.player.canGoPrevious : modelData === "next" ? root.player.canGoNext : root.player.canTogglePlaying)
                background: Rectangle {
                    radius: Tokens.expressive ? Tokens.corner(control.down ? 8 : 16) : 8
                    Behavior on radius {
                        enabled: Tokens.expressive && !Tokens.reducedMotion
                        SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: 0.1 }
                    }
                    color: Tokens.expressive ? Qt.tint(control.modelData === "toggle" ? Tokens.primaryContainer : "transparent",
                        Qt.alpha(control.modelData === "toggle" ? Tokens.primaryContainerInk : Tokens.text,
                            control.down || control.visualFocus ? .10 : control.hovered ? .08 : 0))
                        : control.down || control.hovered ? Qt.alpha(Tokens.hover, 0.6) : "transparent"
                    border.width: control.visualFocus ? (Tokens.expressive ? 2 : 1) : 0
                    border.color: Tokens.accent
                }
                contentItem: Item {
                    MusicTransportIcon {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        name: control.modelData === "toggle" ? (root.player && root.player.isPlaying ? "pause" : "play") : control.modelData
                        ink: Tokens.expressive && control.modelData === "toggle" ? Tokens.primaryContainerInk : Tokens.text
                        opacity: control.enabled ? 1 : 0.35
                    }
                }
                onClicked: {
                    if (!root.player)
                        return;
                    if (modelData === "prev")
                        root.player.previous();
                    else if (modelData === "next")
                        root.player.next();
                    else
                        root.player.togglePlaying();
                }
            }
        }
    }
}
