pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "design"
import "services"
import "settings"
import "modules/island"
import "layout"

ShellRoot {
    id: root
    property bool light: false
    property string material: "lens"
    readonly property string directory: Quickshell.env("HOSHIRA_GLASS_DIR")
    WallpaperPalette { id: colors; source: Qt.resolvedUrl("assets/dusk.png") }
    Binding { target: Tokens; property: "prefs"; value: ({theme: root.light ? "light" : "dark",
        auto_tint: true, auto_accent: true, glass_material: root.material}) }
    Binding { target: Tokens; property: "wallpaperAccent"; value: colors.highlight }
    Binding { target: Tokens; property: "wallpaperTint"; value: colors.shade }
    Binding { target: Tokens; property: "wallpaperSecondary"; value: colors.secondary }

    PanelWindow {
        id: window
        screen: Quickshell.screens[0]
        implicitWidth: 1000
        implicitHeight: 540
        color: "transparent"
        Rectangle {
            id: gallery
            anchors.fill: parent
            color: Tokens.panel
            Grid {
                anchors.centerIn: parent
                columns: 2
                spacing: 16
                Repeater {
                    model: [["classic","Классика"],["frost","Иней"],["lens","Линза"],["prism","Призма"]]
                    Column {
                        id: tile
                        required property var modelData
                        spacing: 10
                        Text {
                            text: tile.modelData[1]
                            font.family: Tokens.headingFont
                            font.pixelSize: 21
                            font.weight: Font.DemiBold
                            color: Tokens.text
                        }
                        Image {
                            id: picture
                            width: 460
                            height: 192
                            source: Qt.resolvedUrl("assets/dusk.png")
                            fillMode: Image.PreserveAspectCrop
                            clip: true
                            Glass {
                                id: capsule
                                anchors.centerIn: parent
                                width: 356
                                height: 64
                                radius: height / 2
                                material: tile.modelData[0]
                                wallpaper: picture
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 18
                                    Text { anchors.verticalCenter: parent.verticalCenter; text: "18:42"; color: Tokens.text; font.family: Tokens.numberFont; font.pixelSize: 22; font.weight: Font.DemiBold }
                                    SettingsFox { width: 68; height: 40 }
                                    Text { anchors.verticalCenter: parent.verticalCenter; text: "24 июн."; color: Tokens.text; font.family: Tokens.uiFont; font.pixelSize: 18 }
                                    Glyph { anchors.verticalCenter: parent.verticalCenter; kind: "wifi"; size: 22 }
                                    Glyph { anchors.verticalCenter: parent.verticalCenter; kind: "sound"; size: 22 }
                                }
                            }
                        }
                    }
                }
            }
        }
        Timer {
            id: render
            interval: 500
            running: true
            onTriggered: {
                console.log("Outputs", Quickshell.screens.length, "API", gallery.GraphicsInfo.api, "palette", colors.colors.length);
                if (Quickshell.screens.length !== 2 || gallery.GraphicsInfo.api === GraphicsInfo.Software || !colors.colors.length)
                    return Qt.exit(1);
                gallery.grabToImage(result => {
                    const path = root.directory + (root.light ? "/light.png" : "/dark.png");
                    if (!result.saveToFile(path)) return Qt.exit(1);
                    if (!root.light) {
                        sample.grabToImage(item => {
                            if (!item.saveToFile(root.directory + "/selector.png")) return Qt.exit(1);
                            root.light = true;
                            render.start();
                        });
                    } else {
                        masks.grabToImage(item => {
                            const path = Quickshell.env("HOME") + "/masks.png";
                            if (!item.saveToFile(path)) return Qt.exit(1);
                            pixels.loadImage("file://" + path);
                        });
                    }
                });
            }
        }
    }
    PanelWindow {
        id: other
        screen: Quickshell.screens[1]
        implicitWidth: 660
        implicitHeight: 460
        color: "transparent"
        BackgroundEffect.blurRegion: Region {
            id: blur
            x: Math.round(menu.surface?.x ?? 0)
            y: Math.round(menu.surface?.y ?? 0)
            width: menu.blurVisible ? menu.width : 0
            height: menu.blurVisible ? menu.height : 0
            radius: Tokens.radius
        }
        Rectangle {
            id: sample
            width: parent.width
            height: choices.implicitHeight + 40
            color: Tokens.panel
            GlassChoices {
                id: choices
                x: 20; y: 20
                width: parent.width - 40
                wallpaperUrl: Qt.resolvedUrl("assets/dusk.png")
                current: Tokens.glassMaterial
            }
        }
        IslandBackdrop {
            id: island
            anchors.horizontalCenter: parent.horizontalCenter
            y: sample.height + 10
            width: 280 + 300 * phase
            height: 42 + 190 * phase
            radius: 21 + 7 * phase
            outputWidth: other.width
            outputHeight: other.height
            offsetX: x
            offsetY: y
            property real phase: menu.visible && !menu.closing ? 1 : 0
            Behavior on phase { NumberAnimation { duration: 100 } }
        }
        GlassWallpaper {
            id: source
            anchors.fill: parent
            visible: false
            path: ""
            enabledSource: root.material === "lens"
        }
        // Transparent controls in isolation. A missing shader, double tint,
        // square corners or an inset gap must fail even when the GPU logs nothing.
        Column {
            id: masks
            anchors.bottom: parent.bottom
            Repeater {
                model: [0, 1, -1, 2, -2]
                Row {
                    id: band
                    required property int modelData
                    Repeater {
                        model: ["classic", "frost", "lens", "prism", "glow"]
                        Item {
                            id: sampleTile
                            required property string modelData
                            width: band.modelData ? 120 : 96
                            height: Math.abs(band.modelData) === 2 ? 54 : 42
                            clip: Math.abs(band.modelData) === 2
                            Glass {
                                x: touchesLeft ? 0 : band.modelData ? 12 : 0
                                y: band.modelData === -2 ? 12 : 0
                                touchesLeft: Math.abs(band.modelData) === 2
                                touchesRight: touchesLeft
                                // A popup owns the gap, even while its contact fades in.
                                contact: touchesLeft ? Qt.vector4d(24, 72, -joinedEdge * 6, 1)
                                                     : Qt.vector4d(0, 0, 0, 0)
                                width: touchesLeft ? 120 : 96; height: 42; radius: 21
                                // These adjacent tiles isolate coverage, without neighbouring shadows.
                                shadow: false
                                material: sampleTile.modelData
                                joinedEdge: Math.sign(band.modelData)
                                wallpaper: source
                            }
                        }
                    }
                }
            }
        }
        Canvas {
            id: pixels
            width: masks.width; height: masks.height
            onImageLoaded: {
                const ctx = getContext("2d");
                ctx.drawImage("file://" + Quickshell.env("HOME") + "/masks.png", 0, 0);
                const data = ctx.getImageData(0, 0, width, height).data;
                const expected = Math.round(255 * Tokens.glass.a);
                const samples = new Set();
                for (let x = 0; x < 480; x += 96) {
                    const pixel = (dx, dy) => 4 * (dy * width + x + dx);
                    for (const dx of [0, 95]) {
                        for (const dy of [0, 41])
                            if (data[pixel(dx, dy) + 3] !== 0) console.error("corner", dx, dy);
                    }
                    // The native Rectangle softens the two outermost arc pixels.
                    const tolerance = x === 0 ? 10 : 2;
                    for (const [dx, dy] of [[48,0],[48,41],[0,21],[95,21],[48,21]])
                        // Smoke uses ±0.75 px AA. At the first pixel centre coverage is 25/27.
                        if (Math.abs(data[pixel(dx, dy) + 3] - (x === 384 && (dx !== 48 || dy !== 21)
                                ? Math.round(expected * 25 / 27) : expected)) > tolerance)
                            console.error("alpha", x, dx, dy, data[pixel(dx, dy) + 3]);
                    const i = pixel(48, 1);
                    samples.add([data[i], data[i+1], data[i+2]].join(","));
                }
                if (samples.size !== 5) return Qt.exit(1);
                // Sample both sides across the old joint. No alpha seam or
                // internal highlight may separate the flare from its body.
                for (let x = 0; x < 600; x += 120) {
                    for (const y of [43, 124]) {
                        const at = dx => 4 * (y * width + x + dx);
                        for (const dx of [10,11,12,13,106,107,108,109])
                            if (Math.abs(data[at(dx)+3] - expected) > 2) {console.error("joint", x, y, dx, data[at(dx)+3]);return Qt.exit(1);}
                        for (const dx of [11,107])
                            for (let c = 0; c < 3; c++)
                                if (Math.abs(data[at(dx)+c] - data[at(dx+1)+c]) > 36) return Qt.exit(1);
                        if (data[at(0)+3] || data[at(119)+3]) return Qt.exit(1);
                    }
                }
                // Both wall contacts must curve out beyond the body. The
                // middle of the added rows must remain transparent.
                for (let x = 0; x < 600; x += 120) {
                    for (const y of [169, 190]) {
                        const alpha = dx => data[4 * (y * width + x + dx) + 3];
                        for (const dx of [0, 2, 117, 119])
                            if (Math.abs(alpha(dx) - expected) > 2) {console.error("wall", x,y,dx,alpha(dx));return Qt.exit(1);}
                        for (const dx of [10, 60, 109])
                            if (alpha(dx) !== 0) return Qt.exit(1);
                    }
                }
                console.log("EDGE_MATERIALS_PASS");
                console.log("MASKS_PASS", samples.size, expected);
                menu.open();
            }
        }
        Item { id: anchor; width: parent.width; height: 42 }
        PanelPopup {
            id: menu
            parent: anchor
            wallpaper: source
            atTop: true
            width: 400
            height: 200
            property int switches: 0
            property int cycle: 0
            onBlurVisibleChanged: switches++
            onOpened: Qt.callLater(() => {
                if (blur.width !== width || switches !== 1 || island.material !== root.material
                    || background.material !== root.material || island.phase !== 1) return Qt.exit(1);
                close();
            })
            onClosed: Qt.callLater(() => {
                if (blur.width !== 0 || switches !== 2 || island.phase !== 0) return Qt.exit(1);
                console.log("BLUR_PASS", root.material, switches);
                switches = 0;
                if (++cycle < 5) {
                    root.material = ["lens", "prism", "frost", "glow", "classic"][cycle];
                    open();
                } else {
                    console.log("GLASS_PASS");
                    Qt.quit();
                }
            })
        }
    }
}
