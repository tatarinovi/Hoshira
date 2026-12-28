pragma ComponentBehavior: Bound
import QtQuick

// One 2 × 3 sheet per solar phase. Hold only the current sheet, and crop the
// selected panorama around the distant shoreline when the meeting card opens.
Canvas {
    id: scene
    objectName: "weatherScene"
    required property string phase
    required property int code
    required property real corner
    readonly property int cell: code >= 95 ? 5
        : (code >= 71 && code <= 77) || code === 85 || code === 86 ? 4
        : code >= 51 ? 3 : code === 45 || code === 48 ? 2 : code >= 2 ? 1 : 0
    readonly property url sheet: Qt.resolvedUrl("../../assets/weather/" + phase + ".webp")
    property url loaded
    property bool ready: false
    function loadSheet(): void {
        if (!available || !visible || !phase) return;
        if (loaded.toString() && loaded !== sheet) unloadImage(loaded);
        loaded = sheet;
        ready = isImageLoaded(loaded);
        if (ready) requestPaint();
        else loadImage(loaded);
    }
    onAvailableChanged: loadSheet()
    onVisibleChanged: if (visible) Qt.callLater(loadSheet)
    onSheetChanged: Qt.callLater(loadSheet)
    onImageLoaded: {
        ready = isImageLoaded(loaded);
        if (ready) requestPaint();
    }
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onCellChanged: requestPaint()
    onCornerChanged: requestPaint()
    onPaint: {
        if (width < 1 || height < 1 || !ready || loaded !== sheet) return;
        const c = getContext("2d");
        c.reset();
        c.save();
        if (corner > 0) {
            c.beginPath();
            c.roundedRect(0, 0, width, height, corner, corner);
            c.clip();
        }
        // Leave an inset around each cell to avoid sampling across the seam.
        const scale = Math.max(width / 760, height / 332);
        const w = width / scale;
        const h = height / scale;
        const x = (cell % 2) * 768 + 4 + (760 - w) * 0.65;
        const y = Math.floor(cell / 2) * 1024 / 3 + 5 + (332 - h) * 0.44;
        c.drawImage(loaded, x, y, w, h, 0, 0, width, height);
        const shade = c.createLinearGradient(0, 0, width, 0);
        shade.addColorStop(0, "rgba(9,18,34,.72)");
        shade.addColorStop(0.56, "rgba(9,18,34,.52)");
        shade.addColorStop(0.8, "rgba(9,18,34,.10)");
        shade.addColorStop(1, "rgba(9,18,34,.36)");
        c.fillStyle = shade;
        c.fillRect(0, 0, width, height);
        const base = c.createLinearGradient(0, height * 0.58, 0, height);
        base.addColorStop(0, "rgba(8,16,29,0)");
        base.addColorStop(1, "rgba(8,16,29,.78)");
        c.fillStyle = base;
        c.fillRect(0, 0, width, height);
        c.restore();
    }
}
