import QtQuick

Image {
    id: preview
    required property WallpaperGallery gallery
    required property string original
    property string thumbnail: ""
    property string sourceRevision: ""
    property bool resolved: false
    // The fragment changes the pixmap cache key without changing the local path.
    source: resolved && original ? gallery.fileUrl(thumbnail || original).toString()
            + (sourceRevision ? "#" + sourceRevision : "") : ""
    asynchronous: true
    cache: !!sourceRevision
    fillMode: Image.PreserveAspectCrop
    clip: true
    onStatusChanged: if (status === Image.Error && thumbnail) thumbnail = ""
    onOriginalChanged: {
        resolved = false;
        sourceRevision = "";
        thumbnail = "";
        Qt.callLater(request);
    }
    function request(): void {
        if (original && gallery)
            gallery.enqueue(preview);
    }
    Component.onDestruction: if (gallery) gallery.cancel(preview)
}
