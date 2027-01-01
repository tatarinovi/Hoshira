pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

// One thumbnail per board. Canvas loads local and HTTPS covers via Qt.
Item {
    id: artwork
    property url picture: ""
    readonly property color accent: colors.primary
    readonly property color secondary: colors.alternate
    QtObject {
        id: colors
        property var hues: []
        property color primary: hues.length ? Tokens.readableAccent(hues[0]) : Tokens.accent
        property color alternate: hues.length > 1 ? Tokens.readableAccent(hues[1]) : Tokens.secondaryAccent
        Behavior on primary { ColorAnimation { duration: Tokens.effectSlow } }
        Behavior on alternate { ColorAnimation { duration: Tokens.effectSlow } }
    }
    Loader {
        active: !!artwork.picture.toString()
        onActiveChanged: if (!active) colors.hues = []
        sourceComponent: Canvas {
            width: 24
            height: 24
            property url sampled: ""
            readonly property url source: artwork.picture
            property url loaded: ""
            function updateImage(): void {
                if (!available || loaded === source || !source.toString()) return;
                if (loaded.toString()) unloadImage(loaded);
                sampled = "";
                loaded = source;
                loadImage(loaded, Qt.size(24, 24));
                if (isImageLoaded(loaded)) requestPaint();
            }
            onSourceChanged: Qt.callLater(updateImage)
            onAvailableChanged: updateImage()
            onImageLoaded: {
                if (isImageError(loaded)) colors.hues = [];
                else requestPaint();
            }
            onPaint: {
                if (loaded !== source || !isImageLoaded(loaded) || sampled === loaded) return;
                sampled = loaded;
                const ctx = getContext("2d");
                ctx.reset();
                ctx.drawImage(loaded, 0, 0, width, height);
                const data = ctx.getImageData(0, 0, width, height).data;
                ctx.clearRect(0, 0, width, height);
                // Weight frequent, chromatic pixels. Ignore transparent borders and
                // near greys. Avoid picking two tints of the same dominant hue.
                const bins = Array.from({length:24}, () => ({score:0, hue:0, sat:0}));
                for (let i = 0; i < data.length; i += 4) {
                    if (data[i+3] < 128) continue;
                    const pixel = Qt.rgba(data[i]/255, data[i+1]/255, data[i+2]/255, 1);
                    const weight = pixel.hslSaturation * (1 - Math.abs(2 * pixel.hslLightness - 1));
                    if (weight < .10) continue;
                    const bin = bins[Math.floor(pixel.hslHue * bins.length) % bins.length];
                    bin.score += weight;
                    bin.hue += weight * pixel.hslHue;
                    bin.sat += weight * pixel.hslSaturation;
                }
                const picks = [];
                for (const bin of bins.sort((a,b) => b.score - a.score)) {
                    if (!bin.score) break;
                    const hue = bin.hue / bin.score;
                    if (picks.length) {
                        const delta = Math.abs(hue - picks[0].hslHue);
                        if (Math.min(delta, 1 - delta) < .15) continue;
                    }
                    picks.push(Qt.hsla(hue, Math.min(.85, bin.sat / bin.score), .56, 1));
                    if (picks.length === 2) break;
                }
                colors.hues = picks;
            }
        }
    }
}
