import QtQuick

// Downsample the original file only when the wallpaper or its crop changes.
Canvas {
    id: sampler
    required property url source
    required property real cropWidth
    required property real cropHeight
    signal sampled(var grid)
    width: 48
    height: 48
    property url loaded
    function updateImage(): void {
        if (!available) return;
        if (loaded.toString() && loaded !== source) unloadImage(loaded);
        loaded = source;
        if (!loaded.toString()) {
            sampled([]);
            return;
        }
        if (isImageLoaded(loaded)) requestPaint();
        else loadImage(loaded, Qt.size(128,128));
    }
    onAvailableChanged: updateImage()
    onSourceChanged: Qt.callLater(updateImage)
    onCropWidthChanged: requestPaint()
    onCropHeightChanged: requestPaint()
    onImageLoaded: {
        if (isImageError(loaded)) sampled([]);
        else requestPaint();
    }
    onPaint: {
        if (!loaded.toString() || loaded !== source || !isImageLoaded(loaded) || !(cropWidth >= 1 && cropHeight >= 1)) return;
        const ctx = getContext("2d");
        ctx.reset();
        const w = width*cropWidth, h = height*cropHeight;
        ctx.drawImage(loaded, (width-w)/2, (height-h)/2, w, h);
        const data = ctx.getImageData(0,0,width,height).data;
        let grid = [];
        for (let i=0; i<data.length; i+=4)
            grid.push((data[i]*0.2126 + data[i+1]*0.7152 + data[i+2]*0.0722)/255);
        ctx.clearRect(0,0,width,height);
        sampled(grid);
    }
}
