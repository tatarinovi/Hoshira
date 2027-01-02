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
    readonly property alias previewBoard: board
    readonly property alias shelfSurface: shelf
    readonly property alias inspectorSurface: inspector
    required property CoreLink link
    property var status: null
    required property string output
    required property var clock
    required property var media
    required property var weather
    signal dismiss()
    readonly property var saved: link.preferences.widgets?.[output] ?? []
    readonly property bool hideNotes: link.conceals("notes", output)
    readonly property string savedEffect: link.preferences.desktop_effect ?? ""
    property string initialEffect: ""
    property string effect: ""
    property var initial: []
    property var draft: []
    property var history: []
    property var future: []
    property int initialIndex:-1
    property int selected:-1
    property bool styling: false
    onStylingChanged: inspectorScroll.contentY = 0
    function restyle(keys: var, value: string): void {
        if (!current) return;
        const card = Object.assign({}, current);
        for (const key of keys) {
            if (value) card[key] = value;
            else delete card[key];
        }
        remember();
        const updated = draft.slice();
        updated[selected] = card;
        draft = updated;
    }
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
    property bool inspectLeft:false
    property int category:0
    readonly property var categories:[Tr.t("widgetEditor.time"), Tr.t("common.weather"), Tr.t("common.music"), Tr.t("widgetEditor.notes"), Tr.t("settings.effects"), Tr.t("common.system"), Tr.t("settings.devices")]
    readonly property var metrics: [["cpu","CPU"],["gpu","GPU"],["ram","RAM"],["swap","Swap"],["temp",Tr.t("widgetEditor.temp")]]
    readonly property var scenes: [
        ["stage",Tr.t("widgetEditor.stage")], ["turntable",Tr.t("widgetEditor.turntable")],
        ["lyrics",Tr.t("widgetEditor.lyrics")], ["city",Tr.t("widgetEditor.city")]
    ]
    readonly property bool scene: current?.kind === "scene"
    readonly property var choices:[
        [["clock", "analog", Tr.t("widgetEditor.analog"), "clock"],
         ["clock", "stack", Tr.t("widgetEditor.stack"), "clock"],
         ["clock", "arc", Tr.t("widgetEditor.arc"), "clock"],
         ["clock", "digits", Tr.t("widgetEditor.digits"), "clock"],
         ["clock", "outline", Tr.t("widgetEditor.outline"), "clock"],
         ["clock", "day", Tr.t("widgetEditor.day"), "clock"],
         ["clock", "", Tr.t("widgetEditor.standard"), "clock"],
         ["calendar", "month", Tr.t("widgetEditor.month"), "history"],
         ["calendar", "", Tr.t("common.date"), "history"]],
        [["weather", "", Tr.t("common.weather"), "brightness"],
         ["weather", "forecast", Tr.t("widgetEditor.forecast"), "brightness"]],
        [["music", "", Tr.t("common.music"), "music"],
         ["music", "poster", Tr.t("widgetStyle.poster"), "music"],
         ["music", "strip", Tr.t("widgetStyle.strip"), "music"],
         ["music", "vinyl", Tr.t("widgetEditor.vinyl"), "music"], ["visualizer","",Tr.t("widgetEditor.visualizer"),"performance"]]
            .concat(scenes.map(s => ["scene",s[0],s[1],"music"])),
        [["note", "", Tr.t("common.note"), "edit"]],
        [],
        metrics.map(m => ["graph",m[0],m[1],"performance"]).concat([["network","",Tr.t("common.network"),"wifi"]]),
        [["bluetooth","",Tr.t("display.bluetooth"),"bluetooth"],["phone","",Tr.t("phone.page"),"phone"]]
    ]
    readonly property string selectedName: catalog.find(row => row[0] === current?.kind)?.[1] ?? ""
    function chooseCategory(kind:string):void {
        const idx = choices.findIndex(row => row.some(v => v[0] === kind));
        if (idx >= 0) category = idx;
    }
    readonly property var current:draft[selected] ?? null
    readonly property var visualizers: draft.map((card,i) => card.kind === "visualizer" ? i : -1).filter(i => i >= 0)
    readonly property bool visualizing: current?.kind === "visualizer"
    readonly property bool edge: visualizing && ["frame", "aura"].includes(current.visualizer_style)
    readonly property int shownWidth: edge || (visualizing && current.full_width)
        ? width : Math.min(width, current?.width ?? 0)
    readonly property int shownHeight: edge ? height : Math.min(height, current?.height ?? 0)
    onSelectedChanged: {
        if (draft[selected]) chooseCategory(draft[selected].kind);
        if (visualizing && !edge) above = current.y >= 500;
    }
    readonly property bool dirty: initialEffect !== effect || JSON.stringify(initial)!==JSON.stringify(draft)
    readonly property bool conflict: !waiting && (initialEffect !== savedEffect || JSON.stringify(initial)!==JSON.stringify(saved))
    readonly property var catalog:[["graph",Tr.t("common.systemLoad"),"performance"],["network",Tr.t("common.network"),"wifi"],["bluetooth",Tr.t("display.bluetooth"),"bluetooth"],["phone",Tr.t("phone.page"),"phone"],["clock",Tr.t("common.clock"),"clock"],["calendar",Tr.t("common.date"),"history"],["weather",Tr.t("common.weather"),"brightness"],["music",Tr.t("common.music"),"music"],["scene",Tr.t("widgetEditor.scene"),"music",scenes],["visualizer",Tr.t("widgetEditor.visualizer"),"performance"],["note",Tr.t("common.note"),"edit"]]
    function load():void {
        initialEffect=savedEffect;effect=savedEffect;initial=saved;draft=saved;history=[];future=[];selected=-1;writing=-1;above=false;category=0;
    }
    Component.onCompleted:{load();if(initialIndex<draft.length)selected=initialIndex;forceActiveFocus();}
    NumberAnimation on opacity {from:0;to:1;duration:Tokens.editorMotion;easing.type:Easing.OutCubic}
    function snapshot():var { return {items:draft,effect:effect}; }
    function restore(state:var):void { draft=state.items;effect=state.effect;selected=-1; }
    function remember():void { history=history.slice(-39).concat([snapshot()]);future=[]; }
    function undo():void {
        if(!history.length)return;
        future=future.concat([snapshot()]);restore(history[history.length-1]);history=history.slice(0,-1);selected=-1;
    }
    function redo():void {
        if(!future.length)return;
        history=history.concat([snapshot()]);restore(future[future.length-1]);future=future.slice(0,-1);selected=-1;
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
        const move = Board.moveLayer(draft,layers.order,first,second);
        if (!move) return;
        remember();
        draft=move.items;
        selected=move.selected;
    }
    function resizeOnce(size: var): void {
        const dims = Board.preset(current, size, visualizing ? width : board.width, visualizing ? height : board.height);
        if (!dims || (dims.height === current.height && (dims.width ?? current.width) === current.width)) return;
        remember();
        change(selected, dims);
    }
    function placement(card: var): var {
        return Board.suggest(card, draft, board.width, board.height, coverage.map, board.x, board.y);
    }
    property bool noSpace: false
    function arrange(): void {
        const point = placement(current);
        noSpace = !point;
        if (!point || (point.x === current.x && point.y === current.y)) return;
        remember();
        change(selected, point);
    }
    onDraftChanged: noSpace = false
    function add(kind:string, face = ""):void {
        if(draft.length>=16)return;
        remember();
        const card=Board.make(kind,draft.length,Tokens.surfaceOpacity);
        if (face) card.face = face;
        if (["graph","network","bluetooth","phone"].includes(kind)) {
            card.width = 312;
            card.height = kind === "phone" ? 132 : 156;
        }
        if (face === "poster") { card.width = 320; card.height = 430; }
        if (face === "strip") { card.width = 500; card.height = 112; }
        if (face === "forecast") {
            card.width = 384;
            card.height = 184;
        }
        if(kind==="clock")card.show_seconds=clock.showSeconds;
        if (kind === "visualizer") {
            card.height = Board.clamp(Math.round(height * 0.42),112,16384);
        } else {
            const point = placement(card);
            if (point) Object.assign(card, point);
            else Board.place(card,draft,board.width,board.height);
        }
        draft=draft.concat([card]);
        selected=draft.length-1;
        if(kind==="note") editNote(selected);
    }
    function editNote(index:int):void {if(hideNotes)return;writing=index;note.text=draft[index].text;note.forceActiveFocus();}
    function save():void {
        if(!dirty){dismiss();return;}
        if(conflict || waiting || !link.ready)return;
        const patch = {};
        if (JSON.stringify(initial) !== JSON.stringify(draft))
            patch.widgets = Board.replaceOutput(link.preferences.widgets,output,draft);
        if (initialEffect !== effect) patch.desktop_effect = effect;
        waiting=true;
        link.send({v:1,op:"set",key:"preferences",value:patch});
        timeout.restart();
    }
    Timer {id:timeout;interval:4000;onTriggered:editor.waiting=false}
    Connections {
        target: editor.link
        function onErrorMessageChanged(){if(editor.link.errorMessage)editor.waiting=false;}
        function onPreferencesChanged(){
            if(!editor.waiting || (editor.link.preferences.desktop_effect ?? "") !== editor.effect)return;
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
    WidgetCoverage {
        id: coverage
        source: board.foreground
        viewportWidth: editor.width
        viewportHeight: editor.height
    }
    WallpaperPalette {
        id: previewPalette
        source: !board.wantsWallAccent ? "" : previewLayers.path
            ? "file://" + previewLayers.path.split("/").map(encodeURIComponent).join("/")
            : Qt.resolvedUrl("../../assets/dusk.png")
    }
    WidgetBoard {
        wallAccent: previewPalette.colors.length ? Tokens.readableAccent(previewPalette.highlight) : Tokens.accent
        foreground: previewLayers.front
        hideNotes: editor.hideNotes
        id: board
        link: editor.link
        status: editor.status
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
        onEndMove:if(editor.history.length && JSON.stringify(editor.history[editor.history.length-1].items)===JSON.stringify(editor.draft))editor.history=editor.history.slice(0,-1)
        onEditText:index=>editor.editNote(index)
    }
    WidgetLayers {
        id:layers
        objectName:"widgetLayersPopup"
        parent:editor
        items:editor.draft
        catalog:editor.catalog
        layered:board.layered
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
        color:Tokens.liquidGlass ? "transparent" : Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.tint,0.98);radius:Tokens.corner(18)
        anchors.horizontalCenter:parent.horizontalCenter
        MouseArea {anchors.fill:parent}
    }
    Card {
        id: shelf
        objectName: "widgetShelf"
        Accessible.name: Tr.t("widgetEditor.widgets")+editor.output
        width: Math.min(editor.width-24,1230)
        height: tools.implicitHeight+28
        y: editor.above ? 12 : editor.height-height-12
        ColumnLayout {
            id: tools
            anchors.centerIn: parent
            width: parent.width-28
            spacing: 10
            RowLayout {
                Layout.fillWidth:true
                spacing:5
                Flow {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 150
                    spacing: 5
                    Repeater {
                        model: editor.categories
                        ActionButton {
                            required property string modelData
                            required property int index
                            objectName: "widgetCategory-" + index
                            text: modelData
                            selected: editor.category === index
                            onClicked: editor.category = index
                        }
                    }
                }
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
            Rectangle { Layout.fillWidth:true; implicitHeight:1; color:Tokens.divider }
            Flow {
                Layout.fillWidth:true
                spacing:6
                Repeater {
                    model: editor.choices[editor.category] ?? []
                    ActionButton {
                        required property var modelData
                        id: choice
                        objectName: "add-" + modelData[0] + "-" + modelData[1]
                        text: modelData[2]
                        implicitWidth: Math.min(198, Math.max(145, (tools.width-30)/6))
                        implicitHeight: 54
                        contentItem: RowLayout {
                            spacing: 7
                            Item {
                                Layout.preferredWidth: 38
                                Layout.fillHeight: true
                                readonly property bool clockFace: choice.modelData[0] === "clock" && !!choice.modelData[1]
                                readonly property bool vinyl: choice.modelData[1] === "vinyl"
                                Loader {
                                    active: parent.vinyl
                                    width: 36; height: 26
                                    anchors.centerIn: parent
                                    sourceComponent: VinylSleeve { playing: true; picture: "" }
                                }
                                Glyph { visible: !parent.clockFace && !parent.vinyl; anchors.centerIn: parent; kind: choice.modelData[3]; size: 21; ink: Tokens.accent }
                                Loader {
                                    anchors.centerIn: parent
                                    width: 144; height: 144; scale: 0.25
                                    active: parent.clockFace
                                    sourceComponent: ClockDial {
                                        spec: ({face:choice.modelData[1],show_date:false,show_weekday:choice.modelData[1]==="day",show_seconds:false})
                                        clock: editor.clock
                                        calendarLocale: Qt.locale(Tr.localeName)
                                        ink: Tokens.text; accent: Tokens.accent; muted: Tokens.muted; secondInk: Tokens.warning
                                    }
                                }
                            }
                            Caption { Layout.fillWidth:true; text:choice.text; elide:Text.ElideRight; font.pixelSize:Tokens.label }
                            Glyph { kind:"plus"; size:16; ink:Tokens.muted }
                        }
                        Accessible.name: Tr.t("widgetEditor.add") + modelData[2] + "»"
                        enabled:editor.draft.length<16
                        onClicked:editor.add(modelData[0],modelData[1])
                    }
                }
                Repeater {
                    model: editor.category === 4 ? ["", "snow", "rain", "sakura", "fireflies"] : []
                    ActionButton {
                        required property string modelData
                        required property int index
                        objectName: "desktopEffect-" + modelData
                        Accessible.description: Tr.t("wallpapers.atmosphere")
                        text: [Tr.t("common.offShort"), Tr.t("wallpapers.snow"), Tr.t("wallpapers.rain"),
                               Tr.t("wallpapers.sakura"), Tr.t("wallpapers.fireflies")][index]
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: selected
                        selected: editor.effect === modelData
                        onClicked: {
                            if (selected) return;
                            editor.remember();
                            editor.effect = modelData;
                        }
                    }
                }
            }
            RowLayout {
                visible: editor.conflict || !!editor.link.errorMessage
                Caption { Layout.fillWidth:true; wrapMode:Text.Wrap; color:Tokens.warning
                    text:editor.conflict ? Tr.t("widgetEditor.layout") : editor.link.errorMessage }
                ActionButton {visible:editor.conflict;text:Tr.t("widgetEditor.load");onClicked:editor.load()}
            }
        }
    }
    Rectangle {
        id: inspector
        objectName: "widgetInspector"
        visible: !!editor.current
        width: Math.min(editor.width-32, (editor.visualizing || editor.scene) ? 600 : 412)
        height: Math.min(editor.height-shelf.height-56, options.implicitHeight+32)
        x: editor.inspectLeft ? 16 : editor.width-width-16
        y: editor.above ? shelf.y+shelf.height+14 : 16
        radius: Tokens.corner(20)
        color: shelf.color
        MouseArea { anchors.fill:parent }
        Flickable {
            anchors.fill:parent
            anchors.margins:16
            clip:true
            contentWidth: width
            contentHeight: options.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            Connections { target: editor; function onSelectedChanged(){ editor.styling=false; editor.noSpace=false; inspectorScroll.contentY=0; } }
            id: inspectorScroll
            ColumnLayout {
                id: options
                width: inspectorScroll.width
                spacing: 10
                RowLayout {
                    Caption { Layout.fillWidth:true; text:editor.selectedName; font.pixelSize: Tokens.title; font.weight:Font.DemiBold }
                    ActionButton {
                        objectName: "widgetStyle"
                        text: Tr.t("common.appearance")
                        selected: editor.styling
                        onClicked: editor.styling = !editor.styling
                    }
                    ActionButton { leadingGlyph:editor.inspectLeft?"next":"back"; Accessible.name:Tr.t("widgetEditor.panel"); onClicked:editor.inspectLeft=!editor.inspectLeft }
                    ActionButton { leadingGlyph:"close"; Accessible.name:Tr.t("common.close"); onClicked:editor.selected=-1 }
                }
                Caption { text: editor.output + "   ·   " + editor.shownWidth+" × "+editor.shownHeight; color:Tokens.muted }
                Rectangle { Layout.fillWidth:true; implicitHeight:1; color:Tokens.divider }
                Loader {
                    active: editor.styling && !!editor.current
                    visible: active
                    Layout.fillWidth: true
                    sourceComponent: WidgetStyleOptions {
                        spec: editor.current ?? ({})
                        onApply: (keys, value) => editor.restyle(keys, value)
                    }
                }
                ColumnLayout {
                    visible: !editor.styling
                    Layout.fillWidth: true
                    spacing: 10
                Caption { text:Tr.t("common.style");font.weight:Font.DemiBold }
            Flow {
                visible:editor.scene || editor.current?.kind==="graph" || editor.current?.kind==="weather" || editor.current?.kind==="clock" || editor.current?.kind==="calendar" || editor.current?.kind==="music"
                Layout.fillWidth:true
                spacing:6
                Repeater {
                    model:editor.scene ? editor.scenes : editor.current?.kind==="graph" ? editor.metrics : editor.current?.kind==="clock"
                        ? [["",Tr.t("widgetEditor.standard")],["analog",Tr.t("widgetEditor.analog")],
                           ["stack",Tr.t("widgetEditor.stack")],["arc",Tr.t("widgetEditor.arc")],
                           ["digits",Tr.t("widgetEditor.digits")],["outline",Tr.t("widgetEditor.outline")],
                           ["day",Tr.t("widgetEditor.day")]]
                        : editor.current?.kind==="weather"
                        ? [["",Tr.t("widgetEditor.standard")],["forecast",Tr.t("widgetEditor.forecast")]]
                        : editor.current?.kind==="music"
                        ? [["",Tr.t("widgetEditor.standard")],["vinyl",Tr.t("widgetEditor.vinyl")],["poster",Tr.t("widgetStyle.poster")],["strip",Tr.t("widgetStyle.strip")]]
                        : [["",Tr.t("widgetEditor.standard")],["month",Tr.t("widgetEditor.month")]]
                    ActionButton {
                        required property var modelData
                        objectName:"chooseFace-" + modelData[0]
                        text:modelData[1]
                        selected:(editor.current?.face ?? (editor.scene ? "stage" : editor.current?.kind === "graph" ? "cpu" : "")) === modelData[0]
                        Accessible.role:Accessible.RadioButton
                        Accessible.checked:selected
                        onClicked:editor.chooseFace(modelData[0])
                    }
                }
            }
            Loader {
                active: editor.visualizing || (editor.scene && editor.current?.face !== "city")
                visible: active
                Layout.fillWidth: true
                sourceComponent: VisualizerOptions {
                    accent: board.selectedAccent
                    albumAccent: board.albumAccent
                    albumSecondary: board.albumSecondary
                    spec: editor.current
                    indices: editor.scene ? [] : editor.visualizers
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
                    visible: Tokens.expressive || (Tokens.liquidGlass && !["solid","clear"].includes(editor.current?.plate_tone))
                    Layout.fillWidth: true
                    Caption { Layout.fillWidth:true; text:backgroundSwitch.text }
                    QuickSwitch {
                        id: backgroundSwitch
                        objectName: "materialBackground"
                        text: Tr.t("widgetEditor.showBackground")
                        checkedState: Tokens.liquidGlass ? Board.liquidPlate(editor.current)
                            : editor.current?.material_background ?? (!editor.visualizing || editor.current?.opacity > 0)
                        onClicked: {
                            if (!editor.current) return;
                            editor.remember();
                            editor.change(editor.selected, Tokens.liquidGlass
                                ? {opacity: checkedState ? 0 : (Tokens.surfaceOpacity || 62)}
                                : {material_background: !checkedState});
                        }
                    }
                }
                RowLayout {
                    visible: !Tokens.expressive && !Tokens.liquidGlass
                    Caption {text:Tr.t("widgetEditor.background")+(editor.current?.opacity??0)+" %"}
                    LevelSlider {
                        Layout.fillWidth:true
                        from:0;to:100;stepSize:1
                        value:editor.current?.opacity??0
                        onPressedChanged:if(pressed)editor.remember()
                        onMoved:if(editor.current)editor.change(editor.selected,{opacity:Math.round(value)})
                    }
                }
                Rectangle { Layout.fillWidth:true; implicitHeight:1; color:Tokens.divider }
                RowLayout {
                    Caption {Layout.fillWidth:true;text:Tr.t("common.position");font.weight:Font.DemiBold}
                ActionButton {
                    objectName:"lockPosition"
                    leadingGlyph:"lock"
                    text: selected ? Tr.t("common.pinnedState") : Tr.t("common.pin")
                    selected: !!editor.current?.locked
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: selected
                    onClicked: editor.toggleLock(editor.selected)
                }
                }
                RowLayout {
                    visible: !editor.edge
                    enabled: !editor.current?.locked
                    Layout.fillWidth: true
                    Caption { Layout.fillWidth: true; text: Tr.t("common.size") }
                    Repeater {
                        model: ["S","M","L",Tr.t("common.auto")]
                        ActionButton {
                            required property int index
                            required property string modelData
                            objectName: "widgetSize-" + index
                            text: modelData
                            onClicked: editor.resizeOnce(index === 3 ? "auto" : index)
                        }
                    }
                }
                ActionButton {
                    objectName: "arrangeWidget"
                    visible: !!coverage.map && !editor.visualizing
                    enabled: !editor.current?.locked && !editor.current?.hidden
                    text: Tr.t("widgetEditor.arrange")
                    onClicked: editor.arrange()
                }
                Caption {
                    visible: editor.noSpace
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: Tr.t("widgetEditor.noSpace")
                }
                Caption {
                    Layout.fillWidth:true;wrapMode:Text.Wrap
                    color:Tokens.muted;font.pixelSize:Tokens.caption
                    text:editor.current?.locked ? Tr.t("widgetEditor.positionSize") : editor.edge ? Tr.t("widgetEditor.screen") : editor.visualizing ? Tr.t("widgetEditor.positionWidth") : Tr.t("widgetEditor.dragShift")
                }
                }
                RowLayout {
                    ActionButton {text:Tr.t("common.text");visible:editor.current?.kind==="note";enabled:!editor.hideNotes;onClicked:editor.editNote(editor.selected)}
                    ActionButton {text:Tr.t("common.delete");leadingGlyph:"trash";onClicked:editor.removeSelected()}
                    Item { Layout.fillWidth:true }
                    ActionButton {text:Tr.t("common.done");selected:true;enabled:editor.link.ready && !editor.waiting && !editor.conflict;onClicked:editor.save()}
                }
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
