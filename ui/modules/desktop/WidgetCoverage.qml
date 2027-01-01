pragma ComponentBehavior: Bound
import QtQuick
import "Board.js" as Board

// Editor-only. Compute one coverage map from the validated cutout and let
// subsequent placements query it without reading or decoding another image.
Item {
    id: sampler
    required property url source
    required property real viewportWidth
    required property real viewportHeight
    readonly property var map: sampler.source.toString() && sample.item ? (sample.item as GridSample).result : null
    Loader {
        id: sample
        active: !!sampler.source.toString() && sampler.viewportHeight > 0 && sampler.viewportWidth > 0
        sourceComponent: GridSample {}
    }
    component GridSample: Canvas {
        id: grid
        width: Math.max(1, Math.round(128 * sampler.viewportWidth / Math.max(sampler.viewportWidth,sampler.viewportHeight)))
        height: Math.max(1, Math.round(128 * sampler.viewportHeight / Math.max(sampler.viewportWidth,sampler.viewportHeight)))
        property var result: null
        property url loaded: ""
        function refresh(): void {
            result = null;
            if (!available || thumb.status !== Image.Ready) return;
            if (loaded !== sampler.source) {
                if (loaded.toString()) unloadImage(loaded);
                loaded = sampler.source;
                loadImage(loaded, Qt.size(thumb.implicitWidth, thumb.implicitHeight));
            }
            if (isImageLoaded(loaded)) requestPaint();
        }
        onImageLoaded: requestPaint()
        onAvailableChanged: refresh()
        onWidthChanged: refresh()
        onHeightChanged: refresh()
        Image {
            id: thumb
            visible: false
            asynchronous: true
            sourceSize.width: 256
            source: sampler.source
            onStatusChanged: grid.refresh()
        }
        onPaint: {
            if (loaded !== sampler.source || !isImageLoaded(loaded) || thumb.status !== Image.Ready || !thumb.implicitWidth || !thumb.implicitHeight) return;
            const scale = Math.max(width/ thumb.implicitWidth, height/ thumb.implicitHeight);
            const w = thumb.implicitWidth * scale, h = thumb.implicitHeight * scale;
            const ctx = getContext("2d");
            ctx.reset();
            ctx.drawImage(loaded, (width-w)/2, (height-h)/2, w, h);
            result = Board.coverage(ctx.getImageData(0,0,width,height).data,width,height);
            ctx.clearRect(0,0,width,height);
        }
    }
}
