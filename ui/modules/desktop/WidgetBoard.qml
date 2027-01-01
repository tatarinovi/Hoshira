pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "Board.js" as Board
import "../../design/Tone.js" as Tone

Item {
    id: board
    property var link: null
    property var status: null
    property url foreground: ""
    property string outputName: ""
    property var luminanceGrid: []
    required property var items
    required property var clock
    required property var weather
    required property var media
    property color wallAccent: Tokens.wallpaperAccent
    readonly property bool wantsWallAccent: visible && items.some(w => !w.hidden && w.widget_color === "wall")
    readonly property color selectedAccent: selected >= 0 ? (cards.itemAt(selected) as WidgetFace)?.widgetAccent ?? Tokens.accent : Tokens.accent
    readonly property color albumAccent: album.accent
    readonly property color albumSecondary: album.secondary
    AlbumPalette {
        id: album
        readonly property bool wanted: board.visible && !!board.Window.window?.visible
            && board.items.some(w => !w.hidden && (w.widget_color === "cover" || w.spectrum_color === "cover"))
        picture: wanted ? board.media?.player?.trackArtUrl || "" : ""
    }
    property int hoveredScene: -1
    property int selected:-1
    property bool editing:false
    property bool hideNotes: false
    readonly property var selection: items[selected] ?? null
    readonly property bool layered: !!foreground.toString()
    readonly property var order: Board.layerOrder(items, layered)
    function depth(index: int): int { return order.length - order.indexOf(index); }
    // The foreground image spans the viewport. Hit-test only real cards.
    function cardAt(x: real, y: real): var {
        for (const index of order) {
            if (index < 0) continue;
            const item = cards.itemAt(index);
            if (item?.visible && item.contains(Qt.point(x-item.x,y-item.y))) return item;
        }
        return null;
    }
    Loader {
        id: cutout
        objectName: "widgetCutout"
        visible: active
        active: board.visible && board.layered && board.items.some(w => !w.hidden && Board.behind(w))
        z: board.depth(-1)
        x: -board.x
        y: -board.y
        width: board.parent.width
        height: board.parent.height
        sourceComponent: LayerFront {
            viewport: board.parent
            offsetX: 0
            offsetY: 0
            source: board.foreground
        }
    }
    readonly property bool fixedEdges: selection?.kind === "visualizer" && ["aura","frame"].includes(selection?.visualizer_style)
    signal select(int index)
    signal change(int index,var patch)
    signal editText(int index)
    signal chooseCity()
    signal contextRequested(int index,point pos)
    signal beginMove()
    signal endMove()
    property real guideX: -1
    property real guideY: -1
    // Cache actual rendered edges once per gesture, ignoring effects and hidden layers.
    function neighbors(index:int):var {
        const x = [], y = [];
        for (let i=0; i<cards.count; ++i) {
            const item = cards.itemAt(i) as WidgetFace;
            if (!item || i===index || !item.visible || item.kind==="visualizer") continue;
            x.push(item.x,item.x+item.width);
            y.push(item.y,item.y+item.height);
        }
        return {x,y};
    }
    Rectangle {
        z: 4 * board.items.length + 2
        visible:board.editing && !board.selection?.hidden && !board.selection?.locked && !board.fixedEdges && !board.selection?.full_width && (board.guideX>=0 || board.selection?.x===500)
        color:Tokens.accent; opacity:0.6
        x: Math.round(board.guideX>=0 ? board.guideX : board.width/2)
        width:1;height:parent.height
    }
    Rectangle {
        z: 4 * board.items.length + 2
        visible:board.editing && !board.selection?.hidden && !board.selection?.locked && !board.fixedEdges && (board.guideY>=0 || board.selection?.y===500)
        color:Tokens.accent; opacity:0.6
        y: Math.round(board.guideY>=0 ? board.guideY : board.height/2)
        width:parent.width;height:1
    }
    Repeater {
        id: cards
        model:board.items.length
        WidgetFace {
            id: card
            link: board.link
            status: board.status
            wallAccent: board.wallAccent
            coverAccent: board.albumAccent
            coverSecondary: board.albumSecondary
            sceneHovered: board.hoveredScene === index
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
            readonly property bool large: visual || kind === "scene"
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
                z: board.order.length + (chosen && movable ? board.order.length + 1 : card.z)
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
                    start=({guides:card.visual ? {x:[],y:[]} : board.neighbors(card.index),luma:card.wallpaperLuma,x:card.x+(card.visual?board.x:0),y:card.y+(card.visual?board.y:0),w:width,h:height});
                    resizing=event.x>width-30 && event.y>height-30;
                    board.beginMove();
                }
                onPositionChanged: event=>{
                    if(!pressed || !start || !movable) return;
                    const p=mapToItem(board,event.x,event.y);
                    const dx=p.x-origin.x,dy=p.y-origin.y;
                    const free=!!(event.modifiers & Qt.ShiftModifier);
                    const ax=Board.alignAxis(start.x+dx+(resizing?start.w:0),resizing?0:start.w,card.areaW,start.guides.x,free,resizing);
                    const ay=Board.alignAxis(start.y+dy+(resizing?start.h:0),resizing?0:start.h,card.areaH,start.guides.y,free,resizing);
                    const patch = {};
                    let w=width, h=height;
                    if (resizing) {
                        if (!card.wide) {
                            w=Board.clamp(Math.round(ax.pos-start.x),card.kind==="scene"?320:180,Math.min(card.large?16384:720,card.areaW-start.x));
                            patch.width=w;
                        }
                        h=Board.clamp(Math.round(ay.pos-start.y),112,Math.min(card.large?16384:600,card.areaH-start.y));
                        patch.height=h;
                    }
                    board.guideX = card.visual || (resizing && start.x+w!==ax.guide) ? -1 : ax.guide;
                    board.guideY = card.visual || (resizing && start.y+h!==ay.guide) ? -1 : ay.guide;
                    // A temporarily smaller output must not overwrite a clamped position.
                    if (!card.wide && card.areaW>w) patch.x=Board.snap(resizing?start.x:ax.pos,card.areaW-w);
                    if (card.areaH>h) patch.y=Board.snap(resizing?start.y:ay.pos,card.areaH-h);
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
                    board.guideX=board.guideY=-1;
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
