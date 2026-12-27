import QtQuick
import Quickshell.Services.SystemTray

QtObject {
    readonly property var model: SystemTray.items
    property var hidden: []
    readonly property var items: model.values.filter(item => !hidden.includes(item.id || item.title))
    readonly property var active: items.filter(item => item.status !== Status.Passive)
    function attention(item: SystemTrayItem): bool {
        return item.status === Status.NeedsAttention;
    }
    function press(item: SystemTrayItem, button: int, popup: var): void {
        if (button === Qt.MiddleButton)
            item.secondaryActivate();
        else if (button === Qt.RightButton || item.onlyMenu) {
            if (item.hasMenu)
                popup.open();
        } else
            item.activate();
    }
    function scroll(item: SystemTrayItem, delta: point): void {
        if (delta.y)
            item.scroll(delta.y, false);
        if (delta.x)
            item.scroll(delta.x, true);
    }
}
