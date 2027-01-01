pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import ".."
import "Board.js" as Board

Popup {
    id: layers
    required property var items
    required property var catalog
    required property int selected
    required property bool above
    required property real toolbarHeight
    signal pick(int index)
    signal reorder(int first,int second)
    signal toggleLock(int index)
    signal toggleVisibility(int index)
    required property bool hideNotes
    property bool layered: false
    readonly property var order: Board.layerOrder(items, layered)
    readonly property int rowHeight: 44
    property int dragIndex: -1
    property real pointerY: 0
    readonly property int destination: dragIndex < 0 ? -1 : Board.clamp(
        Math.floor((pointerY + list.contentY - list.originY) / rowHeight), 0, order.length - 1)
    function pickCurrent(): void {
        const item = order[list.currentIndex];
        if (item >= 0 && dragIndex < 0) pick(item);
    }
    onAboutToHide: dragIndex = -1
    onOrderChanged: dragIndex = -1
    modal:true
    focus:true
    padding:10
    width:Math.min(390,parent.width-24)
    height:Math.min(Math.max(144,parent.height-toolbarHeight-36),420,56+order.length*rowHeight)
    x:Math.round((parent.width-width)/2)
    y:above ? Math.min(toolbarHeight+24,parent.height-height-12) : Math.max(12,parent.height-height-toolbarHeight-24)
    background:PopupSurface {}
    onOpened: {
        list.currentIndex = Math.max(0, order.indexOf(selected));
        list.positionViewAtIndex(list.currentIndex,ListView.Contain);
        list.forceActiveFocus();
    }
    contentItem:ColumnLayout {
        spacing:6
        Text {
            text:Tr.t("widgetLayers.layers")
            font.family:Tokens.uiFont
            font.pixelSize:Tokens.label
            color:Tokens.muted
            Layout.leftMargin:8
            Layout.preferredHeight:24
            verticalAlignment:Text.AlignVCenter
        }
        ListView {
            id:list
            Layout.fillWidth:true
            Layout.fillHeight:true
            model:layers.order
            clip:true
            boundsBehavior:Flickable.StopAtBounds
            ScrollBar.vertical:ScrollBar {}
            Keys.onReturnPressed: layers.pickCurrent()
            Keys.onEnterPressed: layers.pickCurrent()
            Keys.onEscapePressed: event => {
                event.accepted = layers.dragIndex >= 0;
                layers.dragIndex = -1;
            }
            Timer {
                readonly property int direction: layers.pointerY < 20 ? -1 : layers.pointerY > list.height - 20 ? 1 : 0
                running: layers.dragIndex >= 0 && direction !== 0
                    && (direction < 0 ? !list.atYBeginning : !list.atYEnd)
                interval: 24
                repeat: true
                onTriggered: list.contentY = Board.clamp(list.contentY + direction * 8,
                    list.originY, list.originY + Math.max(0, list.contentHeight - list.height))
            }
            // Keep the grab outside virtualized delegates as they scroll off screen.
            MouseArea {
                id: grip
                parent: list
                z: 2
                width: 24
                height: list.height
                preventStealing: true
                hoverEnabled: true
                readonly property int hoveredRow: Math.floor((mouseY + list.contentY - list.originY) / layers.rowHeight)
                cursorShape: layers.dragIndex >= 0 ? Qt.ClosedHandCursor
                    : layers.order[hoveredRow] >= 0 ? Qt.OpenHandCursor : Qt.ArrowCursor
                onPressed: event => {
                    const index = Math.floor((event.y + list.contentY - list.originY) / layers.rowHeight);
                    if (!(layers.order[index] >= 0)) { event.accepted = false; return; }
                    list.cancelFlick();
                    list.forceActiveFocus();
                    layers.pointerY = event.y;
                    layers.dragIndex = index;
                }
                onPositionChanged: event => { if (layers.dragIndex >= 0) layers.pointerY = event.y; }
                onCanceled: layers.dragIndex = -1
                onReleased: event => {
                    if (layers.dragIndex < 0) return;
                    layers.pointerY = event.y;
                    const first = layers.order[layers.dragIndex], second = layers.order[layers.destination];
                    layers.dragIndex = -1;
                    if (first !== second && event.x >= 0 && event.x < list.width && event.y >= 0 && event.y < list.height)
                        layers.reorder(first, second);
                }
            }
            Rectangle {
                parent: list
                z: 3
                visible: layers.dragIndex >= 0 && layers.destination !== layers.dragIndex
                width: list.width - 8
                height: 3
                radius: 1.5
                color: Tokens.accent
                y: (layers.destination + (layers.destination > layers.dragIndex ? 1 : 0)) * layers.rowHeight
                    + list.originY - list.contentY - height / 2
            }
            delegate:RowLayout {
                id:row
                required property int index
                required property int modelData
                readonly property bool marker: modelData === -1
                readonly property var spec: layers.items[modelData]
                readonly property var info: layers.catalog.find(entry=>entry[0]===spec?.kind)
                readonly property bool locked:!!spec?.locked
                width:list.width-8
                height:layers.rowHeight
                opacity: index === layers.dragIndex ? 0.48 : 1
                spacing:4
                Text {
                    objectName: "widgetForeground"
                    visible: row.marker
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: Tr.t("widgetLayers.foreground")
                    font.family: Tokens.uiFont
                    font.pixelSize: Tokens.label
                    color: Tokens.muted
                }
                Item {
                    objectName: "widgetDrag-"+row.modelData
                    visible: !row.marker
                    Layout.preferredWidth: grip.width
                    Layout.fillHeight: true
                    Accessible.name: Tr.t("widgetLayers.drag")
                    Grid {
                        columns: 2
                        spacing: 3
                        anchors.centerIn: parent
                        Repeater {
                            model: 6
                            Rectangle {
                                width: 3
                                height: 3
                                radius: 1.5
                                color: grip.containsMouse && grip.hoveredRow === row.index ? Tokens.accent : Tokens.muted
                            }
                        }
                    }
                }
                ActionButton {
                    visible: !row.marker
                    objectName:"widgetLayer-"+row.modelData
                    Layout.fillWidth:true
                    Layout.minimumWidth:40
                    selected:row.modelData===layers.selected
                    leadingGlyph:row.info?.[2] ?? ""
                    text: (row.info?.[3]?.find(item => item[0] === (row.spec?.face ?? "stage"))?.[1] ?? row.info?.[1] ?? "") + " " + (row.modelData+1)
                        + (!layers.hideNotes && row.spec?.kind==="note" && row.spec.text ? " · "+row.spec.text.split("\n")[0] : "")
                    onClicked: layers.pick(row.modelData)
                }
                PanelIcon {
                    visible: !row.marker
                    objectName:"widgetVisibility-"+row.modelData
                    glyph:row.spec?.hidden ? "eyeOff" : "eye"
                    text:row.spec?.hidden ? Tr.t("widgetLayers.show") : Tr.t("widgetLayers.hide")
                    Accessible.role:Accessible.CheckBox
                    Accessible.checked:!row.spec?.hidden
                    onClicked:layers.toggleVisibility(row.modelData)
                }
                PanelIcon {
                    visible: !row.marker
                    objectName:"widgetLock-"+row.modelData
                    glyph:"lock"
                    text:row.locked ? Tr.t("widgetLayers.allow") : Tr.t("widgetLayers.pinPosition")
                    opacity: row.locked ? 1 : 0.48
                    Accessible.role:Accessible.CheckBox
                    Accessible.checked:row.locked
                    onClicked:layers.toggleLock(row.modelData)
                }
                PanelIcon {
                    visible: !row.marker
                    objectName:"widgetRaise-"+row.modelData
                    glyph:"up"
                    text:Tr.t("widgetLayers.raiseLayer")
                    enabled:row.index > 0
                    onClicked:layers.reorder(row.modelData,layers.order[row.index-1])
                }
                PanelIcon {
                    visible: !row.marker
                    objectName:"widgetLower-"+row.modelData
                    glyph:"down"
                    text:Tr.t("widgetLayers.lowerLayer")
                    enabled:row.index + 1 < layers.order.length
                    onClicked:layers.reorder(row.modelData,layers.order[row.index+1])
                }
            }
        }
    }
}
