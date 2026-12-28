import QtQuick

Image {
    id: preview
    required property WallpaperGallery gallery
    required property string original
    property string thumbnail: ""
    property bool resolved: false
    source: resolved && original ? gallery.fileUrl(thumbnail || original) : ""
    asynchronous: true
    cache: false
    fillMode: Image.PreserveAspectCrop
    clip: true
    onStatusChanged: if (status === Image.Error && thumbnail) thumbnail = ""
    onOriginalChanged: {
        resolved = false;
        thumbnail = "";
        Qt.callLater(request);
    }
    function request(): void {
        if (original && gallery)
            gallery.enqueue(preview);
    }
    Component.onDestruction: if (gallery) gallery.cancel(preview)
}
