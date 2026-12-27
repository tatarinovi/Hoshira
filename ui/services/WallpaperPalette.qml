import QtQuick
import Quickshell

// Quantize once per changed background. Focus selects an existing palette.
ColorQuantizer {
    id: palette
    depth: 3
    rescaleSize: 96
    readonly property color highlight: {
        let best = -1;
        let result = Qt.color("#a8e6d2");
        for (const sample of colors) {
            const l = sample.hslLightness;
            const score = sample.hslSaturation * (1 - Math.abs(2 * l - 1));
            if (score > best) {
                best = score;
                result = Qt.hsla(Math.max(0, sample.hslHue), Math.min(0.82, sample.hslSaturation), 0.77, 1);
            }
        }
        return result;
    }
    readonly property color secondary: {
        let winner = Qt.color("transparent");
        let best = 0;
        for (const sample of colors) {
            const delta = Math.abs(sample.hslHue - highlight.hslHue);
            const distance = Math.min(delta, 1 - delta);
            if (sample.hslSaturation < 0.12 || distance < 0.17) continue;
            const score = distance * Math.sqrt(sample.hslSaturation);
            if (score > best) {
                best = score;
                winner = Qt.hsla(sample.hslHue, Math.max(0.55, Math.min(0.85, sample.hslSaturation)), 0.73, 1);
            }
        }
        return winner;
    }
    readonly property color shade: {
        if (!colors.length)
            return "#242d3b";
        let r = 0, g = 0, b = 0;
        for (const sample of colors) {
            r += sample.r;
            g += sample.g;
            b += sample.b;
        }
        const base = Qt.rgba(r / colors.length, g / colors.length, b / colors.length, 1);
        return Qt.hsla(Math.max(0, base.hslHue), Math.min(0.38, base.hslSaturation), 0.17, 1);
    }
}
