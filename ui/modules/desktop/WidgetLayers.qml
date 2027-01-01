pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import ".."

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

    readonly property var order: {
        const cards = [], effects = [];
        for (let i=items.length-1;i>=0;i--)
            (items[i].kind==="visualizer" ? effects : cards).push(i);
        return cards.concat(effects);
    }
    function neighbor(index:int, direction:int):int {
        const from = order[index], to = order[index+direction];
        if (to === undefined || from === undefined) return -1;
        return (items[from]?.kind==="visualizer") === (items[to]?.kind==="visualizer") ? to : -1;
    }
    modal:true
    focus:true
    padding:10
    width:Math.min(390,parent.width-24)
    height:Math.min(Math.max(144,parent.height-toolbarHeight-36),420,56+items.length*44)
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
            Keys.onReturnPressed: if (currentIndex>=0) layers.pick(layers.order[currentIndex])
            delegate:RowLayout {
                id:row
                required property int index
                required property int modelData
                readonly property var spec: layers.items[modelData]
                readonly property var info: layers.catalog.find(entry=>entry[0]===spec?.kind)
                readonly property int higher:layers.neighbor(index,-1)
                readonly property int lower:layers.neighbor(index,1)
                readonly property bool locked:!!spec?.locked
                width:list.width-8
                height:44
                spacing:4
                ActionButton {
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
                    objectName:"widgetVisibility-"+row.modelData
                    glyph:row.spec?.hidden ? "eyeOff" : "eye"
                    text:row.spec?.hidden ? Tr.t("widgetLayers.show") : Tr.t("widgetLayers.hide")
                    Accessible.role:Accessible.CheckBox
                    Accessible.checked:!row.spec?.hidden
                    onClicked:layers.toggleVisibility(row.modelData)
                }
                PanelIcon {
                    objectName:"widgetLock-"+row.modelData
                    glyph:"lock"
                    text:row.locked ? Tr.t("widgetLayers.allow") : Tr.t("widgetLayers.pinPosition")
                    opacity: row.locked ? 1 : 0.48
                    Accessible.role:Accessible.CheckBox
                    Accessible.checked:row.locked
                    onClicked:layers.toggleLock(row.modelData)
                }
                PanelIcon {
                    objectName:"widgetRaise-"+row.modelData
                    glyph:"up"
                    text:Tr.t("widgetLayers.raiseLayer")
                    enabled:row.higher>=0
                    onClicked:layers.reorder(row.modelData,row.higher)
                }
                PanelIcon {
                    objectName:"widgetLower-"+row.modelData
                    glyph:"down"
                    text:Tr.t("widgetLayers.lowerLayer")
                    enabled:row.lower>=0
                    onClicked:layers.reorder(row.modelData,row.lower)
                }
            }
        }
    }
}
