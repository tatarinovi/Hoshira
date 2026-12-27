pragma ComponentBehavior: Bound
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
            failed(link.needsUpdate ? "Обновите ядро Sorae" : "Нет связи с ядром");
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
                            gallery.failed("В галерее нет изображений. Выберите папку в настройках обоев.");
                        return;
                    }
                } catch (e) {}
                gallery.failed("Не удалось открыть папку галереи");
            }
        }
    }
}
