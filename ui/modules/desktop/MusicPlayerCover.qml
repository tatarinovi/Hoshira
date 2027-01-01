// Adapted from Trendorin/yami 4.0.1 shell/src/cover.rs and scene.rs.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../island"

Loader {
    id: art
    required property url picture
    required property string cover
    required property bool playing
    property color accent: Tokens.accent
    property bool preview: false
    active: visible
    sourceComponent: cover === "vinyl" ? sleeve : cover === "disc" ? disc : square
    Component {
        id: sleeve
        VinylSleeve { accent: art.accent; picture: art.picture; playing: art.playing }
    }
    Component {
        id: disc
        Rectangle {
            color: "#151519"
            radius: width / 2
            border.color: art.accent
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: parent.width * (0.92 + 0.024 * index)
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.color: Qt.alpha("white", 0.15)
                }
            }
            YandexArtwork {
                id: label
                anchors.centerIn: parent
                // Without a shader mask, inscribe the square label in the record.
                width: parent.width * (software ? 0.63 : 0.9)
                height: width
                picture: art.picture
                resolution: 512
                round: true
                RotationAnimator on rotation {
                    running: art.playing && label.ready && !art.preview && !Tokens.reducedMotion
                    from: 0
                    to: 360
                    duration: 4190
                    loops: Animation.Infinite
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.085
                height: width
                radius: width / 2
                border.color: art.accent
                color: parent.color
            }
        }
    }
    Component {
        id: square
        Rectangle {
            id: pictureBox
            color: Tokens.container
            readonly property bool cubes: art.cover === "cubes"
            readonly property int cells: Math.min(24, Math.max(8, Math.round(width / 8)))
            clip: true
            Glyph {
                visible: !image.ready
                anchors.centerIn: parent
                kind: "music"
                ink: art.accent
                size: Math.round(parent.width * 0.4)
            }
            AlbumArt {
                id: image
                anchors.fill: parent
                visible: ready
                requestedSource: art.picture
                sourceSize: Qt.size(precision, precision)
                readonly property int precision: pictureBox.cubes ? pictureBox.cells : 512
                smooth: !pictureBox.cubes
                onStatusChanged: {
                    if (status === Image.Ready && pictureBox.cubes && !art.preview && !Tokens.reducedMotion)
                        settle.restart();
                }
            }
            // One static bevel texture for all cells. Reveal it row by row from below.
            Canvas {
                id: bevel
                anchors.fill: parent
                visible: pictureBox.cubes && image.ready
                readonly property int cells: pictureBox.cells
                onCellsChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    for (let i = 0; i < cells; ++i) {
                        const edge = Math.round(width * i / cells);
                        ctx.fillStyle = "#37000000";
                        ctx.fillRect(0, edge - 1, width, 1);
                        ctx.fillRect(edge - 1, 0, 1, height);
                        ctx.fillStyle = "#32ffffff";
                        ctx.fillRect(0, edge, width, 1);
                    }
                }
            }
            Rectangle {
                width: parent.width
                height: Math.round(settle.fraction * pictureBox.cells) * parent.height / pictureBox.cells
                color: parent.color
                visible: pictureBox.cubes && settle.running && !Tokens.reducedMotion
                NumberAnimation {
                    id: settle
                    property real fraction: 0
                    target: settle
                    property: "fraction"
                    from: 1
                    to: 0
                    duration: Tokens.revealMotion
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
