pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../services"
import "../../design"
import "Board.js" as Board

FocusScope {
    id: editor
    required property CoreLink link
    required property string output
    required property var clock
    required property var media
    required property var weather
    signal dismiss()
    readonly property var saved: link.preferences.widgets?.[output] ?? []
    readonly property bool hideNotes: link.conceals("notes", output)
    property var initial: []
    property var draft: []
    property var history: []
    property var future: []
    property int initialIndex:-1
    property int selected:-1
    readonly property bool needsSeconds:draft.some(w=>!w.hidden && w.kind==="clock" && w.show_seconds)
    function removeSelected():void {
        if(!current)return;
        remember();
        draft=draft.filter((v,i)=>i!==selected);
        selected=-1;
    }
    function chooseFace(name:string):void {
        if (!current || (current.face ?? "") === name) return;
        remember();
        const updated = draft.slice();
        const card = Object.assign({}, current);
        if (name) card.face = name;
        else delete card.face;
        updated[selected] = card;
        draft = updated;
    }
    function clockOption(key:string):bool {
        return current?.[key] ?? (key === "show_seconds" ? clock.showSeconds : key !== "local_contrast");
    }
    function toggleClock(key:string):void {
        if(current?.kind!=="clock")return;
        const patch={};
        patch[key]=!clockOption(key);
        remember();
        change(selected,patch);
    }
    property int writing:-1
    property bool waiting:false
    property bool above:false
    readonly property var current:draft[selected] ?? null
    readonly property var visualizers: draft.map((card,i) => card.kind === "visualizer" ? i : -1).filter(i => i >= 0)
    readonly property bool visualizing: current?.kind === "visualizer"
    readonly property bool edge: visualizing && ["frame", "aura"].includes(current.visualizer_style)
    readonly property int shownWidth: edge || (visualizing && current.full_width)
        ? width : Math.min(width, current?.width ?? 0)
    readonly property int shownHeight: edge ? height : Math.min(height, current?.height ?? 0)
    onSelectedChanged: if (visualizing && !edge) above = current.y >= 500
    readonly property bool dirty:JSON.stringify(initial)!==JSON.stringify(draft)
    readonly property bool conflict: !waiting && JSON.stringify(initial)!==JSON.stringify(saved)
    readonly property var catalog:[["clock",Tr.t("common.clock"),"clock"],["calendar",Tr.t("common.date"),"history"],["weather",Tr.t("common.weather"),"brightness"],["music",Tr.t("common.music"),"music"],["visualizer",Tr.t("widgetEditor.visualizer"),"performance"],["note",Tr.t("common.note"),"edit"]]
    function load():void {
        initial=saved;draft=saved;history=[];future=[];selected=-1;writing=-1;
    }
    Component.onCompleted:{load();if(initialIndex<draft.length)selected=initialIndex;forceActiveFocus();}
    NumberAnimation on opacity {from:0;to:1;duration:Tokens.editorMotion;easing.type:Easing.OutCubic}
    function remember():void { history=history.slice(-39).concat([draft]);future=[]; }
    function undo():void {
        if(!history.length)return;
        future=future.concat([draft]);draft=history[history.length-1];history=history.slice(0,-1);selected=-1;
    }
    function redo():void {
        if(!future.length)return;
        history=history.concat([draft]);draft=future[future.length-1];future=future.slice(0,-1);selected=-1;
    }
    function change(index:int,patch:var):void {
        const updated=draft.slice();
        updated[index]=Object.assign({},updated[index],patch);
        draft=updated;
    }
    function toggleVisibility(index:int):void {
        if (!draft[index]) return;
        remember();
        change(index,{hidden:!draft[index].hidden});
    }
    function toggleLock(index:int):void {
        if (!draft[index]) return;
        remember();
        change(index,{locked:!draft[index].locked});
    }
    function reorder(first:int,second:int):void {
        if (!draft[first] || !draft[second] || first===second) return;
        if ((draft[first].kind==="visualizer") !== (draft[second].kind==="visualizer")) return;
        remember();
        const next=draft.slice();
        next[first]=draft[second];
        next[second]=draft[first];
        draft=next;
        selected=second;
    }
    function add(kind:string):void {
        if(draft.length>=16)return;
        remember();
        const card=Board.make(kind,draft.length,Tokens.surfaceOpacity);
        if(kind==="clock")card.show_seconds=clock.showSeconds;
        if (kind === "visualizer") {
            card.height = Board.clamp(Math.round(height * 0.42),112,16384);
        } else Board.place(card,draft,board.width,board.height);
        draft=draft.concat([card]);
        selected=draft.length-1;
        if(kind==="note") editNote(selected);
    }
    function editNote(index:int):void {if(hideNotes)return;writing=index;note.text=draft[index].text;note.forceActiveFocus();}
    function save():void {
        if(!dirty){dismiss();return;}
        if(conflict || waiting || !link.ready)return;
        const map=Board.replaceOutput(link.preferences.widgets,output,draft);
        waiting=true;
        link.setOption("widgets",map);
        timeout.restart();
    }
    Timer {id:timeout;interval:4000;onTriggered:editor.waiting=false}
    Connections {
        target: editor.link
        function onErrorMessageChanged(){if(editor.link.errorMessage)editor.waiting=false;}
        function onPreferencesChanged(){
            if(!editor.waiting)return;
            const data=editor.link.preferences.widgets?.[editor.output] ?? [];
            if(data.length===editor.draft.length && data.every((v,i)=>Object.keys(v).every(k=>v[k]===editor.draft[i][k])))editor.dismiss();
        }
    }
    WallLayers {
        id: previewLayers
        link: editor.link
        path: editor.link.wallpapers[editor.output] ?? editor.link.wallpapers["*"] ?? ""
    }
    Rectangle {anchors.fill:parent;color:Tokens.scrim;visible: !previewLayers.front.toString()}
    MouseArea {anchors.fill:parent;onClicked:editor.selected=-1}
    WidgetBoard {
        foreground: previewLayers.front
        hideNotes: editor.hideNotes
        id: board
        outputName: editor.output
        luminanceGrid: editor.link.luminanceMaps[editor.output] ?? []
        anchors.fill:parent
        anchors.margins:16
        anchors.topMargin:72;anchors.bottomMargin:72
        items:editor.draft
        weather:editor.weather;media:editor.media;clock:editor.clock
        editing:true
        selected:editor.selected
        onContextRequested:(index,pos)=>{
            editor.selected=index;
            const p=board.mapToItem(editor,pos);
            actions.x=Math.max(8,Math.min(p.x,editor.width-actions.width-8));
            actions.y=Math.max(8,Math.min(p.y,editor.height-actions.height-8));
            actions.open();
        }
        onSelect:index=>editor.selected=index
        onChange:(index,patch)=>editor.change(index,patch)
        onBeginMove:editor.remember()
        onEndMove:if(editor.history.length && JSON.stringify(editor.history[editor.history.length-1])===JSON.stringify(editor.draft))editor.history=editor.history.slice(0,-1)
        onEditText:index=>editor.editNote(index)
    }
    WidgetLayers {
        id:layers
        objectName:"widgetLayersPopup"
        parent:editor
        items:editor.draft
        catalog:editor.catalog
        selected:editor.selected
        above:editor.above
        toolbarHeight:tools.implicitHeight+28
        onPick:index=>{editor.selected=index;close();}
        hideNotes: editor.hideNotes
        onToggleVisibility:index=>editor.toggleVisibility(index)
        onToggleLock:index=>editor.toggleLock(index)
        onReorder:(first,second)=>editor.reorder(first,second)
        onClosed:editor.forceActiveFocus()
    }
    Popup {
        id:actions
        objectName:"widgetActions"
        focus:true
        padding:8
        background:PopupSurface {}
        contentItem:ActionButton {
            text:Tr.t("common.deleteWidget")
            leadingGlyph:"trash"
            onClicked:{actions.close();editor.removeSelected();}
        }
    }
    component Caption: Text {
        color:Tokens.text;font.family:Tokens.uiFont;font.pixelSize:Tokens.body
    }
    component HistoryButton: ActionButton {
        id: historyButton
        required property bool forward
        text: forward ? Tr.t("widgetEditor.retry") : Tr.t("widgetEditor.cancel")
        enabled: forward ? !!editor.future.length : !!editor.history.length
        onClicked: forward ? editor.redo() : editor.undo()
        contentItem: Item {
            implicitWidth: 18
            Glyph {
                anchors.centerIn: parent
                size: 18
                kind: "shot_undo"
                transform: Scale { origin.x: 9; xScale: historyButton.forward ? -1 : 1 }
            }
        }
        Hint { showing: historyButton.hovered || historyButton.visualFocus; text: historyButton.text }
    }
    component Card: Rectangle {
        color:Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.tint,0.98);radius:Tokens.corner(18)
        anchors.horizontalCenter:parent.horizontalCenter
        MouseArea {anchors.fill:parent}
    }
    Card {
        width:Math.min(editor.width-24,760);height:tools.implicitHeight+28
        y:editor.above?12:editor.height-height-12
        ColumnLayout {
            id:tools
            anchors.centerIn:parent;width:parent.width-28;spacing:9
            RowLayout {
                Caption {text:Tr.t("widgetEditor.widgets")+editor.output; font.weight:Font.DemiBold; Layout.fillWidth:true;elide:Text.ElideRight}
                ActionButton {
                    objectName: "widgetLayers"
                    visible: !!editor.draft.length
                    text: Tr.t("widgetEditor.layers") + editor.draft.length
                    onClicked: layers.open()
                }
                ActionButton {leadingGlyph:editor.above?"down":"up";Accessible.name:Tr.t("widgetEditor.panel");onClicked:editor.above=!editor.above}
                HistoryButton { forward: false }
                HistoryButton { forward: true }
                ActionButton {text:Tr.t("common.cancel");onClicked:editor.dismiss()}
                ActionButton {text:Tr.t("common.done");selected:true;enabled:editor.link.ready && !editor.waiting && !editor.conflict;onClicked:editor.save()}
            }
            Flow {
                Layout.fillWidth:true;spacing:6
                Repeater {
                    model:editor.catalog
                    ActionButton {
                        required property var modelData
                        text:"+ " + modelData[1];leadingGlyph:modelData[2]
                        Accessible.name: Tr.t("widgetEditor.add") + modelData[1] + "»"
                        enabled:editor.draft.length<16
                        onClicked:editor.add(modelData[0])
                    }
                }
            }
            Loader {
                active: editor.visualizing
                visible: active
                Layout.fillWidth: true
                sourceComponent: VisualizerOptions {
                    spec: editor.current
                    indices: editor.visualizers
                    selected: editor.selected
                    screenWidth: editor.width
                    screenHeight: editor.height
                    onPick: index => editor.selected = index
                    onRemember: editor.remember()
                    onChange: patch => {
                        if (patch.y === 0 || patch.y === 1000) editor.above = patch.y === 1000;
                        editor.change(editor.selected, patch);
                    }
                }
            }
            Flow {
                visible:editor.current?.kind==="clock" || editor.current?.kind==="calendar"
                Layout.fillWidth:true
                spacing:6
                Repeater {
                    model:editor.current?.kind==="clock"
                        ? [["",Tr.t("widgetEditor.standard")],["analog",Tr.t("widgetEditor.analog")],
                           ["stack",Tr.t("widgetEditor.stack")],["arc",Tr.t("widgetEditor.arc")]]
                        : [["",Tr.t("widgetEditor.standard")],["month",Tr.t("widgetEditor.month")]]
                    ActionButton {
                        required property var modelData
                        objectName:"chooseFace-" + modelData[0]
                        text:modelData[1]
                        selected:(editor.current?.face ?? "") === modelData[0]
                        Accessible.role:Accessible.RadioButton
                        Accessible.checked:selected
                        onClicked:editor.chooseFace(modelData[0])
                    }
                }
            }
            Flow {
                visible:editor.current?.kind==="clock"
                Layout.fillWidth:true
                spacing:6
                Repeater {
                    model:[["show_date",Tr.t("widgetEditor.showDate")],["show_weekday",Tr.t("widgetEditor.showWeekday")],["show_seconds",Tr.t("widgetEditor.showSeconds")],["local_contrast",Tr.t("widgetEditor.localContrast")]]
                    ActionButton {
                        required property var modelData
                        objectName:modelData[0]
                        text:modelData[1]
                        selected:editor.clockOption(modelData[0])
                        leadingGlyph:selected?"check":""
                        Accessible.role:Accessible.CheckBox
                        Accessible.checked:selected
                        onClicked:editor.toggleClock(modelData[0])
                    }
                }
            }
            RowLayout {
                visible:!!editor.current
                Caption {text:editor.shownWidth+" × "+editor.shownHeight}
                Caption {visible: opacitySlider.visible; text:Tr.t("widgetEditor.background")+(editor.current?.opacity??0)+" %"}
                LevelSlider {
                    Layout.fillWidth:true
                    id: opacitySlider
                    visible: !Tokens.expressive || editor.current?.kind === "visualizer"
                    from:0;to:100;stepSize:1
                    value:editor.current?.opacity??0
                    onPressedChanged:if(pressed)editor.remember()
                    onMoved:if(editor.current)editor.change(editor.selected,{opacity:Math.round(value)})
                }
                ActionButton {
                    objectName:"lockPosition"
                    leadingGlyph:"lock"
                    text: selected ? Tr.t("common.pinnedState") : Tr.t("common.pin")
                    selected: !!editor.current?.locked
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: selected
                    onClicked: editor.toggleLock(editor.selected)
                }
                ActionButton {text:Tr.t("common.text");visible:editor.current?.kind==="note";enabled:!editor.hideNotes;onClicked:editor.editNote(editor.selected)}
                ActionButton {
                    text:Tr.t("common.delete");leadingGlyph:"trash"
                    onClicked:editor.removeSelected()
                }
            }
            RowLayout {
                Caption {
                    Layout.fillWidth:true;wrapMode:Text.Wrap
                    color:editor.conflict || editor.link.errorMessage ? Tokens.warning : Tokens.muted
                    font.pixelSize:Tokens.caption
                    text: editor.conflict ? Tr.t("widgetEditor.layout") : editor.link.errorMessage
                        || (editor.current?.locked ? Tr.t("widgetEditor.positionSize") : editor.edge ? Tr.t("widgetEditor.screen") : editor.visualizing ? Tr.t("widgetEditor.positionWidth")
                            : Tr.t("widgetEditor.dragShift"))
                }
                ActionButton {visible:editor.conflict;text:Tr.t("widgetEditor.load");onClicked:editor.load()}
            }
        }
    }
    Rectangle {
        anchors.fill:parent;visible:editor.writing>=0;color:Tokens.scrim
        MouseArea {anchors.fill:parent}
        Caption {
            anchors.centerIn: parent
            visible: editor.hideNotes
            text: Tr.t("widgetEditor.untilEscCancel")
        }
        Card {
            visible: !editor.hideNotes
            enabled: visible
            anchors.verticalCenter:parent.verticalCenter
            width:Math.min(450,editor.width-32);height:282
            ColumnLayout {
                anchors.fill:parent;anchors.margins:18
                Caption {text:Tr.t("common.note");font.weight:Font.DemiBold}
                ScrollView {
                    Layout.fillHeight:true;Layout.fillWidth:true;clip:true
                    TextArea {
                        id:note
                        color:Tokens.text;wrapMode:TextEdit.Wrap
                        font.family:Tokens.uiFont;font.pixelSize:Tokens.body
                        placeholderText:Tr.t("widgetEditor.enterText");placeholderTextColor:Tokens.muted
                        background:Rectangle {radius:Tokens.radius;color:Tokens.surface}
                    }
                }
                RowLayout {
                    Caption {text:note.length+" / 512";Layout.fillWidth:true}
                    ActionButton {text:Tr.t("common.cancel");onClicked:{editor.writing=-1;editor.forceActiveFocus();}}
                    ActionButton {
                        text:Tr.t("common.apply");selected:true;enabled:note.length<=512
                        onClicked:{editor.remember();editor.change(editor.writing,{text:note.text});editor.writing=-1;editor.forceActiveFocus();}
                    }
                }
            }
        }
    }
    Keys.onEscapePressed:if(writing>=0){writing=-1;forceActiveFocus();}else dismiss()
    Keys.onPressed:event=>{
        if(writing>=0)return;
        if(event.matches(StandardKey.Undo))undo();
        else if(event.matches(StandardKey.Redo))redo();
        else if(event.matches(StandardKey.Save))save();
        else return;
        event.accepted=true;
    }
}
