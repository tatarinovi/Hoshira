pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../design"

Popup {
    id: menu
    required property var options
    property string current: ""
    signal chosen(var item)
    width: 216
    y: parent.height + 5
    margins: 8
    padding: 6
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: PopupSurface {}
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Tokens.fade } }
    contentItem: ListView {
        id: list
        clip: true
        implicitHeight: Math.min(5, count) * (34 + Tokens.delta)
        model: menu.options
        boundsBehavior: Flickable.StopAtBounds
        delegate: ActionButton {
            required property var modelData
            required property int index
            objectName: menu.objectName + "-" + index
            width: list.width
            height: 34 + Tokens.delta
            text: modelData.name
            selected: String(modelData.id) === menu.current
            leadingGlyph: selected ? "check" : ""
            onClicked: {
                const value = modelData;
                menu.close();
                menu.chosen(value);
            }
        }
    }
}
