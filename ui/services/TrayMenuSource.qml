import QtQuick
import Quickshell

QsMenuOpener {
    readonly property var model: children
    readonly property var entries: model.values
    function trigger(entry: QsMenuEntry): void {
        entry.triggered();
    }
}
