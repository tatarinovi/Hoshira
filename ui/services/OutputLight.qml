pragma ComponentBehavior: Bound
import QtQuick

// Sample the committed frame only. No framebuffer reads or per-frame sampling.
Loader {
    id: output
    required property var link
    required property Image frame
    required property string outputName
    required property bool editing
    readonly property var prefs: link.preferences
    active: !!outputName && (editing || prefs.theme_mode === "wallpaper"
        || (prefs.widgets?.[outputName] ?? []).some(w => !w.hidden && w.kind === "clock" && w.local_contrast))

    property string published: ""
    function clear(): void {
        if (!published || !link) return;
        const next = Object.assign({}, link.luminanceMaps);
        delete next[published];
        link.luminanceMaps = next;
        published = "";
    }
    onActiveChanged: if (!active) clear()
    onOutputNameChanged: {
        clear();
        (item as WallpaperLight)?.requestPaint();
    }
    Component.onDestruction: clear()
    sourceComponent: WallpaperLight {
        source: output.frame?.source ?? ""
        cropWidth: Math.max(1, (output.frame?.paintedWidth ?? 0) / Math.max(1, output.frame?.width ?? 0))
        cropHeight: Math.max(1, (output.frame?.paintedHeight ?? 0) / Math.max(1, output.frame?.height ?? 0))
        onSampled: grid => {
            if (!output.active) return;
            if (!grid.length) {
                output.clear();
                return;
            }
            const next = Object.assign({}, output.link.luminanceMaps);
            next[output.outputName] = grid;
            output.published = output.outputName;
            output.link.luminanceMaps = next;
        }
    }
}
