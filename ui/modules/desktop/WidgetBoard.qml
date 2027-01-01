pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "Board.js" as Board
import "../../design/Tone.js" as Tone

Item {
    id: board
    property string outputName: ""
    property var luminanceGrid: []
    required property var items
    required property var clock
    required property var weather
    required property var media
    property int selected:-1
    property bool editing:false
    property bool hideNotes: false
    readonly property var selection: items[selected] ?? null
    // Visualizers are always behind cards. Array order is the persistent Z order.
    function depth(index: int): int {
        return index + (items[index]?.kind==="visualizer" ? 0 : items.length);
    }
    readonly property bool fixedEdges: ["aura","frame"].includes(selection?.visualizer_style)
    signal select(int index)
    signal change(int index,var patch)
    signal editText(int index)
    signal chooseCity()
    signal contextRequested(int index,point pos)
    signal beginMove()
    signal endMove()
    Rectangle {
        z: 4 * board.items.length + 2
        visible:board.editing && !board.selection?.hidden && !board.selection?.locked && !board.fixedEdges && !board.selection?.full_width && board.selection?.x===500
        color:Tokens.accent; opacity:0.6
        anchors.horizontalCenter:parent.horizontalCenter
        width:1;height:parent.height
    }
    Rectangle {
        z: 4 * board.items.length + 2
        visible:board.editing && !board.selection?.hidden && !board.selection?.locked && !board.fixedEdges && board.selection?.y===500
        color:Tokens.accent; opacity:0.6
        anchors.verticalCenter:parent.verticalCenter
        width:parent.width;height:1
    }
    Repeater {
        model:board.items.length
        WidgetFace {
            id: card
            visible: !spec.hidden
            hideNotes: board.hideNotes
            editing: board.editing
            onChooseCity: if (!board.editing) board.chooseCity()
            outputName: board.outputName
            required property int index
            objectName: "desktopCard-" + index
            spec:board.items[index] ?? ({kind:"",width:0,height:0,x:0,y:0,opacity:0,text:""})
            weather:board.weather
            media:board.media
            clock:board.clock
            readonly property bool visual: kind==="visualizer"
            readonly property bool edges: visual && ["frame","aura"].includes(spec.visualizer_style)
            readonly property bool wide: edges || (visual && !!spec.full_width)
            // Conventional cards stay in the safe area. Effects use the output.
            readonly property real areaW: visual ? board.parent.width : board.width
            readonly property real areaH: visual ? board.parent.height : board.height
            width: wide ? areaW : Math.min(spec.width,areaW)
            height: edges ? areaH : Math.min(spec.height,areaH)
            x: Board.position(spec.x,areaW-width) - (visual ? board.x : 0)
            y: Board.position(spec.y,areaH-height) - (visual ? board.y : 0)
            // Use output coordinates, including the board's safe-area margins.
            wallpaperLuma: {
                if (spec.hidden || kind !== "clock" || !spec.local_contrast) return -1;
                if (drag.start) return drag.start.luma;
                const screen = board.parent;
                if (!screen?.width || !screen.height) return -1;
                return Tone.average(board.luminanceGrid, (board.x + x) / screen.width,
                    (board.y + y) / screen.height, width / screen.width, height / screen.height);
            }
            z: board.depth(index)
            border.width: board.editing ? 1 : 0
            border.color: Tokens.divider
            // Only the edit handles move in front. Keep the actual stacking visible.
            MouseArea {
                id: drag
                parent: board
                x: card.x
                y: card.y
                width: card.width
                height: card.height
                readonly property bool chosen: board.selected===card.index
                readonly property bool movable: !card.edges && !card.spec.locked
                z: board.items.length * (card.visual ? 2 : 3) + (card.visual ? 0 : 1) + (chosen && movable ? board.items.length : card.index)
                visible: board.editing && !card.spec.hidden
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point origin
                property var start: null
                property bool resizing
                hoverEnabled:true
                cursorShape: !movable ? Qt.PointingHandCursor :
                    (resizing && pressed || (mouseX>width-30 && mouseY>height-30)) ? Qt.SizeFDiagCursor : Qt.SizeAllCursor
                onPressed: event=>{
                    board.select(card.index);
                    if (!movable || event.button!==Qt.LeftButton) return;
                    origin=mapToItem(board,event.x,event.y);
                    start=({luma:card.wallpaperLuma,x:card.x+(card.visual?board.x:0),y:card.y+(card.visual?board.y:0),w:width,h:height});
                    resizing=event.x>width-30 && event.y>height-30;
                    board.beginMove();
                }
                onPositionChanged: event=>{
                    if(!pressed || !start || !movable) return;
                    const p=mapToItem(board,event.x,event.y);
                    const dx=p.x-origin.x,dy=p.y-origin.y;
                    const w=resizing && !card.wide ? Board.clamp(Math.round(start.w+dx),180,Math.min(card.visual?16384:720,card.areaW-start.x)) : width;
                    const h=resizing ? Board.clamp(Math.round(start.h+dy),112,Math.min(card.visual?16384:600,card.areaH-start.y)) : height;
                    const free=resizing || !!(event.modifiers & Qt.ShiftModifier);
                    const patch = {};
                    if (resizing) {
                        if (!card.wide) patch.width=w;
                        patch.height=h;
                    }
                    // Never overwrite a dimension or normalized position that only
                    // changed because this output temporarily got smaller.
                    if (!card.wide && card.areaW>w) patch.x=Board.snap(start.x+(resizing?0:dx),card.areaW-w,free);
                    if (card.areaH>h) patch.y=Board.snap(start.y+(resizing?0:dy),card.areaH-h,free);
                    board.change(card.index,patch);
                }
                onClicked:event=>{
                    if (event.button===Qt.RightButton) board.contextRequested(card.index,mapToItem(board,event.x,event.y));
                }
                onDoubleClicked: event=> {
                    if (event.button===Qt.LeftButton && card.spec.kind==="note") board.editText(card.index);
                }
                function finish(): void {
                    if (!start) return;
                    start=null;
                    board.endMove();
                }
                onReleased: finish()
                onCanceled: finish()
                Rectangle {
                    anchors.fill: parent
                    visible: drag.chosen
                    color: "transparent"
                    radius: card.radius
                    border.width: 2
                    border.color: Tokens.accent
                }
                Rectangle {
                    visible: drag.movable
                    anchors.right:parent.right; anchors.bottom:parent.bottom; anchors.margins:10
                    width:11;height:11;radius:6;color:Tokens.accent
                }
            }
        }
    }
}
