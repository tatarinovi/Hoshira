pragma ComponentBehavior: Bound
import QtQuick
import "../../services"

Item {
    id: page
    required property LiveActivities live
    required property Notices notifications
    signal activate(string key)
    signal dismiss()
    implicitWidth: 416
    implicitHeight: tasks.active ? 268 : deck.implicitHeight
    readonly property int count: live.keys.length
    onCountChanged: {
        if (!count) dismiss();
        else if (!live.keys.some(key => key.startsWith("task:"))) tasks.active = false;
    }
    ActivityDeck {
        id: deck
        anchors.fill: parent
        live: page.live
        visible: !tasks.active
        Component.onCompleted: firstIndex = Math.max(0, live.keys.indexOf(live.selected))
        onActivate: key => {
            if (key.startsWith("task:")) tasks.active = true;
            else page.activate(key);
        }
    }
    Loader {
        id: tasks
        anchors.fill: parent
        active: false
        sourceComponent: TaskPane {
            entries: page.live.tasks
            notifications: page.notifications
            onBack: tasks.active = false
        }
    }
}
