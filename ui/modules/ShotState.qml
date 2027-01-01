import QtQuick

// The layer surfaces are views of one selection and one undo history.
QtObject {
    property rect bounds
    property string output: ""
    property bool dragging: false
    property string windowPath: ""
    property bool sampling: false
    property string tool: "arrow"
    property color ink
    property int weight: 3
    property var marks: []
    property var draft: null
    property var past: []
    property var future: []
    property int selected: -1
    function clear(): void {
        bounds = Qt.rect(0,0,0,0);
        windowPath = "";
        sampling = false;
        tool = "arrow";
        selected = -1;
        marks = [];
        draft = null;
        past = [];
        future = [];
    }
}
