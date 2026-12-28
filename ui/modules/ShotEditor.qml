pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import "../design"
import "ShotGeometry.js" as Geo

FocusScope {
    property string executable: ""
    id: editor
    objectName: "shotEditor"
    required property rect selection
    required property Image frame
    required property string resultPath
    signal pickColor()
    signal commit(bool copy)
    signal reset()
    signal dismiss()
    property string tool: "arrow"
    property color ink: Tokens.accent
    property int weight: 3
    property var marks: []
    property var future: []
    property var draft: null
    property bool saving: false
    property bool recognizing: false
    property bool copyImage: true
    property string error: ""
    readonly property real sx: frame.sourceSize.width / Math.max(1,width)
    readonly property real sy: frame.sourceSize.height / Math.max(1,height)
    readonly property int leftPx: Math.ceil(selection.x*sx)
    readonly property int topPx: Math.ceil(selection.y*sy)
    readonly property int pixelsWide: Math.floor(selection.right*sx)-leftPx
    readonly property int pixelsHigh: Math.floor(selection.bottom*sy)-topPx
    readonly property var tools: [
        ["select","Выбор · V",Qt.Key_V,"м"],["arrow","Стрелка · A",Qt.Key_A,"ф"],
        ["rect","Рамка · R",Qt.Key_R,"к"],["pen","Перо · P",Qt.Key_P,"з"],
        ["number","Номер · N",Qt.Key_N,"т"],["text","Текст · T",Qt.Key_T,"е"],
        ["blur","Размытие · B",Qt.Key_B,"и"]
    ]
    property var past: []
    property int selected: -1
    readonly property var current: marks[selected] ?? null
    readonly property var focusedMark: current && !input.visible ? draft ?? current : null
    readonly property var rendered: {
        if (!draft && !input.visible) return marks;
        const copy=marks.slice();
        if (input.visible && selected>=0) copy.splice(selected,1);
        else if (draft && selected>=0) copy[selected]=draft;
        else if (draft) copy.push(draft);
        return copy;
    }
    Component.onCompleted: forceActiveFocus()
    onRenderedChanged: paint.requestPaint()
    function apply(next:var):void {
        past=past.slice(-99).concat([marks]);
        marks=next;
        future=[];
    }
    function add(mark:var):void { apply(marks.concat([mark])); }
    function replace(mark:var):void {
        if (current && mark!==current) {
            const next=marks.slice();
            next[selected]=mark;
            apply(next);
        }
    }
    function remove():void {
        if (!current) return;
        apply(marks.filter((_,i)=>i!==selected));
        selected=-1;
    }
    function pick(index:int):void {
        selected=index;
        if (current) { weight=current.weight; ink=current.ink; }
    }
    function style(color:color,size:int):void {
        ink=color;
        weight=size;
        if (current && !input.visible && current.tool!=="blur") {
            const m=Object.assign({},current,{ink:ink,weight:weight});
            replace(Geo.move(m,0,0,selection.width,selection.height));
        }
    }
    function finishText(cancel=false):void {
        if (!input.visible) return;
        if (!cancel && input.text.trim()) {
            const m={tool:"text",x:input.x,y:input.y,text:input.text,ink:ink,weight:weight,
                w:input.contentWidth,h:input.contentHeight,size:input.font.pixelSize};
            if (current) replace(m); else add(m);
        }
        input.visible=false;
        input.focus=false;
        input.text="";
        forceActiveFocus();
    }
    function choose(name:string):void {
        menu="";
        finishText();
        selected=-1;
        tool=name;
        forceActiveFocus();
    }
    function undo():void {
        finishText();
        if (!past.length || draft) return;
        selected=-1;
        future=future.concat([marks]);
        marks=past[past.length-1];
        past=past.slice(0,-1);
    }
    function redo():void {
        if (!future.length || draft) return;
        selected=-1;
        past=past.concat([marks]);
        marks=future[future.length-1];
        future=future.slice(0,-1);
    }
    function shortcut(e:var):bool {
        menu="";
        if (input.visible) return false;
        const ctrl = e.modifiers & Qt.ControlModifier;
        const key = e.key;
        if (draw.pressed || saving || recognition.active) return true;
        if (!ctrl && (key === Qt.Key_O || e.text.toLowerCase() === "щ")) {
            save(false, true);
            return true;
        }
        if (ctrl && (key === Qt.Key_Z || key === Qt.Key_Y)) {
            if (key === Qt.Key_Y || (e.modifiers & Qt.ShiftModifier)) redo(); else undo();
        } else if (ctrl && (key === Qt.Key_S || key === Qt.Key_C)) save(key === Qt.Key_C);
        else if (current && (key===Qt.Key_Delete || key===Qt.Key_Backspace)) remove();
        else if (current && [Qt.Key_Left,Qt.Key_Right,Qt.Key_Up,Qt.Key_Down].includes(key)) {
            const step=e.modifiers & Qt.ShiftModifier ? 10 : 1;
            replace(Geo.move(current,key===Qt.Key_Left ? -step : key===Qt.Key_Right ? step : 0,
                key===Qt.Key_Up ? -step : key===Qt.Key_Down ? step : 0,selection.width,selection.height));
        } else {
            const match=tools.find(t=>t[2]===key || t[3]===e.text.toLowerCase());
            if (!match || ctrl) return false;
            choose(match[0]);
        }
        return true;
    }
    function save(copy: bool, ocr = false, translate = false): void {
        if (saving || draw.pressed || recognition.active) return;
        finishText();
        if (frame.status !== Image.Ready) {
            error="Кадр ещё не готов";
            return;
        }
        error = "";
        requestTranslation = translate;
        recognizing = ocr;
        copyImage = copy;
        saving = true;
        paint.requestPaint();
    }
    Item {
        x: editor.selection.x
        y: editor.selection.y
        width: editor.selection.width
        height: editor.selection.height
        clip: true
        Canvas {
            id: paint
            anchors.fill: parent
            antialiasing: true
            canvasSize: Qt.size(editor.pixelsWide,editor.pixelsHigh)
            canvasWindow: Qt.rect(0,0,canvasSize.width,canvasSize.height)
            onPaint: {
                const c = getContext("2d");
                c.reset();
                if (editor.frame.status !== Image.Ready) return;
                const w = canvasSize.width, h = canvasSize.height;
                const items = editor.rendered;
                // Build a miniature from the selected pixels only. Resizing
                // the entire frame could bleed content across crop edges.
                let miniature;
                if (items.some(m => m.tool === "blur")) {
                    const sw = Math.max(1, Math.round(width / 10));
                    const sh = Math.max(1, Math.round(height / 10));
                    c.drawImage(editor.frame,editor.leftPx,editor.topPx,w,h,0,0,sw,sh);
                    miniature = c.getImageData(0,0,sw,sh);
                }
                c.drawImage(editor.frame,editor.leftPx,editor.topPx,w,h,0,0,w,h);
                c.scale(w/width,h/height);
                for (const m of items) {
                    const dx=m.ex-m.x, dy=m.ey-m.y;
                    c.fillStyle=m.ink;
                    c.strokeStyle=m.ink;
                    c.lineWidth=m.weight;
                    c.lineJoin="round";
                    c.lineCap="round";
                    if (m.tool === "blur") {
                        c.save();
                        c.beginPath();
                        c.rect(Math.min(m.x,m.ex), Math.min(m.y,m.ey), Math.abs(dx), Math.abs(dy));
                        c.clip();
                        // Qt's software canvas uses nearest-neighbour scaling for
                        // ImageData. Average shifted samples within this clip.
                        let samples = 0;
                        for (const x of [0, -4, 4]) {
                            for (const y of [0, -4, 4]) {
                                c.globalAlpha = 1 / (++samples);
                                c.drawImage(miniature,x,y,width,height);
                            }
                        }
                        c.restore();
                    } else if (m.tool === "pen") {
                        c.beginPath();
                        c.moveTo(m.points[0],m.points[1]);
                        for (let i=2;i<m.points.length;i+=2) c.lineTo(m.points[i],m.points[i+1]);
                        c.stroke();
                    } else if (m.tool === "number") {
                        c.save();
                        c.beginPath();
                        c.arc(m.x,m.y,Geo.radius(m),0,2*Math.PI);
                        c.fill();
                        c.fillStyle=(0.299*m.ink.r + 0.587*m.ink.g + 0.114*m.ink.b > 0.55) ? "#101219" : "#ffffff";
                        c.font="bold "+(Geo.radius(m)+(m.value<10 ? 2 : 0))+"px '"+Tokens.numberFont+"'";
                        c.textAlign="center";
                        c.textBaseline="middle";
                        c.fillText(String(m.value),m.x,m.y);
                        c.restore();
                    } else if (m.tool === "text") {
                        c.font=(16+2*m.weight)+"px '"+Tokens.uiFont+"'";
                        c.textBaseline="top";
                        c.fillText(m.text,m.x,m.y);
                    } else if (m.tool === "rect") {
                        c.strokeRect(Math.min(m.x,m.ex), Math.min(m.y,m.ey),Math.abs(dx),Math.abs(dy));
                    } else {
                        const length = Math.sqrt(dx*dx + dy*dy);
                        if (length < 1) continue;
                        // One filled outline keeps the tip at the pointer even on short drags.
                        const head = Math.min(length*0.48, 8 + 3.2*m.weight);
                        const wing = head*0.43;
                        const neck = Math.min(m.weight*0.6, wing*0.48);
                        const tail = neck*0.6;
                        const join = length - head*0.76;
                        c.save();
                        c.translate(m.x,m.y);
                        c.rotate(Math.atan2(dy,dx));
                        c.beginPath();
                        c.moveTo(tail,-tail);
                        c.lineTo(join,-neck);
                        c.lineTo(length-head,-wing);
                        c.lineTo(length,0);
                        c.lineTo(length-head,wing);
                        c.lineTo(join,neck);
                        c.lineTo(tail,tail);
                        c.arc(tail,0,tail,Math.PI/2,Math.PI*1.5);
                        c.closePath();
                        c.fill();
                        c.restore();
                    }
                }
                if (editor.saving) Qt.callLater(exportImage);
            }
            function exportImage(): void {
                if (!editor.saving) return;
                if (!save(editor.resultPath,canvasSize)) {
                    editor.error = "Не удалось сохранить PNG";
                    editor.saving = false;
                } else if (editor.recognizing) {
                    editor.saving = false;
                    recognition.active = true;
                } else editor.commit(editor.copyImage);
            }
        }
        // These guides are siblings of the export canvas and never enter the PNG.
        Rectangle {
            visible: !!editor.focusedMark && editor.focusedMark.tool!=="arrow"
            readonly property var bounds: editor.focusedMark ? Geo.box(editor.focusedMark) : null
            x: (bounds?.x ?? 0)-3; y: (bounds?.y ?? 0)-3
            width: (bounds?.w ?? 0)+6; height: (bounds?.h ?? 0)+6
            color: "transparent"
            border.width: 1
            border.color: Tokens.accent
            radius: 3
        }
        Repeater {
            model: editor.focusedMark ? Geo.handles(editor.focusedMark) : []
            Rectangle {
                required property var modelData
                x: modelData[0]-5; y: modelData[1]-5
                width: 10; height: 10; radius: 5
                color: Tokens.accent
                border.width: 2; border.color: Tokens.panel
            }
        }
        MouseArea {
            id: draw
            anchors.fill: parent
            property point start
            property int handle: -1
            readonly property bool selecting: editor.tool==="select"
            cursorShape: selecting ? (pressed && editor.current ? Qt.ClosedHandCursor : Qt.ArrowCursor)
                                   : editor.tool==="text" ? Qt.IBeamCursor : Qt.CrossCursor
            enabled: !editor.saving
            onPressed: e => {
                editor.finishText();
                start=Qt.point(e.x,e.y);
                if (selecting) {
                    const handles=editor.current ? Geo.handles(editor.current) : [];
                    handle=handles.findIndex(p=>Math.hypot(p[0]-e.x,p[1]-e.y)<=9);
                    if (handle<0) editor.pick(Geo.pick(editor.marks,e.x,e.y));
                    return;
                }
                if (editor.tool==="text") {
                    input.x=e.x; input.y=e.y; input.visible=true; input.forceActiveFocus();
                    return;
                }
                const m={tool:editor.tool,x:e.x,y:e.y,ex:e.x,ey:e.y,weight:editor.weight,ink:editor.ink};
                if (m.tool==="pen") m.points=[m.x,m.y];
                if (m.tool==="number") {
                    m.value=1+editor.marks.reduce((n,v)=>Math.max(n,v.value ?? 0),0);
                    editor.add(Geo.move(m,0,0,width,height));
                } else editor.draft=m;
            }
            onDoubleClicked: e => {
                if (!selecting || editor.current?.tool!=="text") { e.accepted=false; return; }
                input.x=editor.current.x; input.y=editor.current.y;
                input.text=editor.current.text;
                input.visible=true; input.forceActiveFocus(); input.selectAll();
            }
            onPositionChanged: e => {
                if (!pressed) return;
                const x=Geo.clamp(e.x,0,width), y=Geo.clamp(e.y,0,height);
                if (selecting) {
                    if (editor.current)
                        editor.draft=handle<0 ? Geo.move(editor.current,x-start.x,y-start.y,width,height)
                            : Geo.resize(editor.current,handle,x,y);
                    return;
                }
                const m=editor.draft;
                if (!m) return;
                if (m.tool==="pen") {
                    const p=m.points;
                    if (Math.hypot(p[p.length-2]-x,p[p.length-1]-y)<1.5) return;
                    p.push(x,y);
                    editor.draft=Object.assign({},m,{x:Math.min(x,m.x),y:Math.min(y,m.y),
                        ex:Math.max(x,m.ex),ey:Math.max(y,m.ey)});
                } else editor.draft=Object.assign({},m,{ex:x,ey:y});
            }
            onReleased: {
                const m=editor.draft;
                if (!m) return;
                if (selecting) editor.replace(m);
                else if (Math.abs(m.ex-m.x)+Math.abs(m.ey-m.y)>2) editor.add(m);
                editor.draft=null;
            }
            onCanceled: editor.draft=null
        }
        TextInput {
            id: input
            objectName: "shotText"
            visible: false
            font.family: Tokens.uiFont
            font.pixelSize: 16+editor.weight*2
            color: editor.ink
            onAccepted: editor.finishText()
            Keys.onReturnPressed: editor.finishText()
            Keys.onEnterPressed: editor.finishText()
            Keys.onEscapePressed: editor.finishText(true)
        }
    }
    property string menu: ""
    Keys.onEscapePressed: e => {
        if (menu) menu=""; else e.accepted=false;
    }
    property bool requestTranslation: false
    component ShotButton: T.AbstractButton {
        id: button
        property string symbol: ""
        property string tip: text
        property bool primary: false
        property bool highlighted: false
        property color swatch: "transparent"
        readonly property color inkColor: primary ? Tokens.accentInk : highlighted ? Tokens.accent : Tokens.text
        implicitWidth: text ? contentItem.implicitWidth+22 : 36
        implicitHeight: 36
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: tip
        opacity: enabled ? 1 : 0.42
        HoverHandler { enabled: button.enabled; cursorShape: Qt.PointingHandCursor }
        background: HoverFill {
            radius: Tokens.radius
            targetColor: button.primary ? (button.hovered ? Qt.tint(Tokens.accent,Qt.alpha(Tokens.accentInk,0.12)) : Tokens.accent)
                : button.highlighted ? Tokens.panelSelection : button.hovered ? Tokens.hover : "transparent"
        }
        contentItem: Item {
            implicitWidth: contents.implicitWidth
            Row {
                id: contents
                anchors.centerIn: parent
                spacing: 7
                Glyph { visible: !!button.symbol; kind: button.symbol; ink: button.inkColor; size: 18; anchors.verticalCenter: parent.verticalCenter }
                Rectangle {
                    visible: button.swatch.a>0
                    width: 18; height: 18; radius: 9
                    color: button.swatch
                    border.color: button.highlighted ? Tokens.text : Qt.alpha(Tokens.text,0.25)
                    border.width: button.highlighted ? 2 : 1
                }
                Text { visible: !!text; text: button.text; font.family: Tokens.uiFont; font.pixelSize: Tokens.label; font.weight: Font.Medium; color: button.inkColor; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        Hint { showing: button.hovered && !button.down && !editor.menu; text: button.tip }
    }
    component Strip: PopupSurface {
        MouseArea { anchors.fill: parent }
    }
    Strip {
        id: toolsBar
        objectName: "shotTools"
        width: 48
        height: toolList.implicitHeight+12
        readonly property bool leftSide: editor.selection.right+width+22>editor.width && editor.selection.x>width+22
        x: leftSide ? editor.selection.x-width-12 : Math.min(editor.width-width-10,editor.selection.right+12)
        y: Math.max(10,Math.min(editor.height-height-10,Math.round(editor.selection.y+(editor.selection.height-height)/2)))
        Column {
            id: toolList
            anchors.centerIn: parent
            spacing: 2
            Repeater {
                model: editor.tools
                ShotButton {
                    required property var modelData
                    objectName: "shot-"+modelData[0]
                    symbol: "shot_"+modelData[0]
                    tip: modelData[1]
                    highlighted: editor.tool===modelData[0]
                    onClicked: editor.choose(modelData[0])
                }
            }
            Rectangle { width: 22; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Qt.alpha(Tokens.text,0.15) }
            ShotButton {
                objectName: "shotStyle"
                swatch: editor.ink
                tip: "Цвет и толщина · "+editor.weight+" px"
                highlighted: editor.menu==="style"
                onClicked: editor.menu="style"
            }
            ShotButton { symbol:"shot_undo"; tip:"Отменить · Ctrl+Z"; enabled:editor.past.length>0; onClicked: editor.undo() }
            ShotButton { symbol:"more"; tip:"Правка"; onClicked:editor.menu="edit" }
        }
    }
    Strip {
        id: actions
        objectName: "shotActions"
        width: actionList.implicitWidth+12
        height: actionList.implicitHeight+12
        x: {
            const end = editor.width-width-10;
            const left = toolsBar.x-width-12;
            const right = toolsBar.x+toolsBar.width+12;
            if (left<10 && right<=end) return right;
            return Math.max(10,Math.min(end,left,editor.selection.right-width));
        }
        y: editor.selection.bottom+height+22<=editor.height ? editor.selection.bottom+12 :
            editor.selection.y>=height+52 ? editor.selection.y-height-42 : editor.height-height-10
        Row {
            id: actionList
            anchors.centerIn: parent
            spacing: 2
            ShotButton { symbol:"shot_ocr"; text:"Распознать"; tip:"Распознать · O"; onClicked:editor.save(false,true) }
            ShotButton { objectName:"shotMore"; symbol:"more"; tip:"Ещё"; onClicked:editor.menu="more" }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 20; color: Qt.alpha(Tokens.text,0.15) }
            ShotButton { symbol:"shot_save"; text:"Сохранить"; tip:"Сохранить · Ctrl+S"; onClicked:editor.save(false) }
            ShotButton { symbol:"shot_copy"; text:"В буфер"; tip:"В буфер · Ctrl+C"; primary:true; onClicked:editor.save(true) }
            ShotButton { symbol:"close"; tip:"Закрыть · Esc"; onClicked:editor.dismiss() }
        }
    }
    MouseArea {
        anchors.fill:parent
        visible: !!editor.menu
        acceptedButtons: Qt.AllButtons
        onPressed: editor.menu=""
    }
    Strip {
        id: flyout
        visible: !!editor.menu
        readonly property bool below: editor.menu==="more"
        width: choices.implicitWidth+16
        height: choices.implicitHeight+16
        x: Math.max(10,Math.min(editor.width-width-10,below ? actions.x+90-width/2 :
            toolsBar.x+toolsBar.width+width+18<editor.width ? toolsBar.x+toolsBar.width+8 : toolsBar.x-width-8))
        y: below ? (actions.y+actions.height+height+18<=editor.height ? actions.y+actions.height+8 : actions.y-height-8)
            : Math.max(10,Math.min(editor.height-height-10,toolsBar.y+toolsBar.height-height))
        Column {
            id: choices
            anchors.centerIn: parent
            Column {
                visible: editor.menu==="more"
                ShotButton { objectName:"shotTranslate"; text:"Перевести"; width:192; onClicked:{ editor.menu=""; editor.save(false,true,true); } }
                ShotButton { objectName:"openShotPicker"; text:"Пипетка · I"; width:192; onClicked:{editor.menu="";editor.finishText();editor.pickColor();} }
                ShotButton { text:"Заново · Backspace"; width:192; onClicked:editor.reset() }
            }
            Column {
                visible: editor.menu==="edit"
                ShotButton { text:"Повторить · Ctrl+Y"; enabled:editor.future.length>0; onClicked:{editor.menu="";editor.redo();} }
                ShotButton { text:"Удалить · Del"; enabled:!!editor.current && !input.visible; onClicked:{editor.menu="";editor.remove();} }
            }
            Column {
                visible: editor.menu==="style"
                Row {
                    Repeater {
                        model: [Tokens.accent,"#ffffff","#15151a","#ff565e","#ffc252","#47da94","#62aeff"]
                        ShotButton {
                            required property var modelData
                            swatch: modelData
                            tip: String(modelData)
                            highlighted: Qt.colorEqual(swatch,editor.ink)
                            onClicked: editor.style(swatch,editor.weight)
                        }
                    }
                }
                Row {
                    Repeater {
                        model: [3,5,8]
                        ShotButton {
                            required property int modelData
                            objectName: "shotWeight"+modelData
                            width:84
                            text:modelData+" px"
                            highlighted: editor.weight===modelData
                            onClicked: editor.style(editor.ink,modelData)
                        }
                    }
                }
            }
        }
    }
    Text {
        visible: !!editor.error
        x: actions.x
        y: actions.y>editor.height/2 ? actions.y-height-6 : actions.y+actions.height+6
        width: actions.width
        text: editor.error
        color: Tokens.warning
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.caption
        wrapMode: Text.Wrap
    }
    Loader {
        id: recognition
        anchors.fill: parent
        active: false
        focus: active
        sourceComponent: ShotOcr {
            translateOnOpen: editor.requestTranslation
            executable: editor.executable
            path: editor.resultPath
            onCopied: editor.dismiss()
            onBack: {
                recognition.active = false;
                editor.forceActiveFocus();
            }
        }
    }
}
