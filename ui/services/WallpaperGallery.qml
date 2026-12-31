pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtCore
import Quickshell.Io

QtObject {
    id: gallery
    required property CoreLink link
    required property string output
    readonly property string current: link.wallpapers[output] ?? link.wallpapers["*"] ?? ""
    readonly property string configured: link.preferences.gallery_folder ?? ""
    readonly property string folder: configured || link.preferences.rotation_folder
        || (current ? (current.slice(0, current.lastIndexOf("/")) || "/")
                    : decodeURIComponent(StandardPaths.writableLocation(StandardPaths.PicturesLocation).toString().slice(7)))
    signal listed(var paths)
    signal failed(string message)
    // Only delegates created by the view enter this queue. Ignore stale replies.
    readonly property var waiting: []
    property var batch: []
    property bool supported: true
    function cancel(item: var): void {
        const i = waiting.indexOf(item);
        if (i >= 0) waiting.splice(i, 1);
    }
    function enqueue(item: var): void {
        cancel(item);
        waiting.push(item);
        Qt.callLater(pump);
    }
    function pump(): void {
        if (batch.length || previews.running || !waiting.length) return;
        if (!supported || !link.executable) {
            for (const item of waiting.splice(0)) if (item) item.resolved = true;
            return;
        }
        batch = waiting.splice(0, 4).filter(Boolean).map(item => ({item, path: item.original}));
        if (!batch.length) {
            Qt.callLater(pump);
            return;
        }
        previews.command = [link.executable, "wallpaper", "thumbnails", ...batch.map(job => job.path)];
        previews.running = true;
    }
    readonly property Process previews: Process {
        stdout: StdioCollector { id: result }
        onExited: {
            let reply = null;
            try { reply = JSON.parse(result.text); } catch (_) {}
            const files = reply?.files ?? [];
            if (files.length !== gallery.batch.length) gallery.supported = false;
            gallery.batch.forEach((job, i) => {
                if (job.item && job.item.original === job.path) {
                    job.item.thumbnail = files[i] || "";
                    job.item.sourceRevision = reply?.revisions?.[i] ?? "";
                    job.item.resolved = true;
                }
            });
            gallery.batch = [];
            Qt.callLater(gallery.pump);
        }
    }

    function fileUrl(path: string): url {
        return "file://" + path.split("/").map(s => encodeURIComponent(s)).join("/");
    }
    function save(path: string, allOutputs = false): void {
        const map = allOutputs ? {"*": path} : Object.assign({}, link.wallpapers);
        if (!allOutputs) {
            if (path)
                map[output] = path;
            else
                delete map[output];
        }
        link.send({v: 1, op: "set", key: "wallpapers", value: map});
    }
    function load(): void {
        if (!link.ready || !link.executable || link.needsUpdate) {
            failed(link.needsUpdate ? Tr.t("common.coreHoshira") : Tr.t("common.noConnectionCore"));
            return;
        }
        scan.command = [link.executable, "wallpaper", "list", folder];
        scan.running = true;
    }
    readonly property Process scan: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const reply = JSON.parse(text);
                    if (reply.ok) {
                        if (reply.files.length)
                            gallery.listed(reply.files);
                        else
                            gallery.failed(Tr.t("wallpaperGallery.noImagesSelectFolderSettings"));
                        return;
                    }
                } catch (e) {}
                gallery.failed(Tr.t("wallpaperGallery.failedOpenFolderGallery"));
            }
        }
    }
}
