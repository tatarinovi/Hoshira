pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../design"
import "../services"
import "../modules"
import "../modules/desktop"
import "../modules/desktop/Board.js" as Board

Scope {
    id: tools
    readonly property alias captureService: recorder
    required property CoreLink link
    required property string activeOutput
    required property var timeSource
    property var status: null
    required property var weather
    required property var media
    property point origin:Qt.point(-1,-1)
    property int widgetIndex:-1
    property string originalLayout:""
    readonly property var widgets:link.preferences.widgets?.[output] ?? []
    readonly property bool widgetMenu:page==="tools" && widgetIndex>=0
    readonly property string previewEffect: (editorLoader.item as WidgetEditor)?.effect ?? link.preferences.desktop_effect ?? ""
    readonly property bool previewSeconds:(editorLoader.item as WidgetEditor)?.needsSeconds ?? false
    function contextMenu(target:string,point:point,index=-1):void {
        if(editing)return;
        open("tools",target);
        origin=point;
        widgetIndex=index;
        originalLayout=JSON.stringify(widgets);
    }
    function widgetAction(remove:bool):void {
        if(!widgetMenu || !link.ready)return;
        if(!widgets[widgetIndex] || JSON.stringify(widgets)!==originalLayout) {
            page="";
            feedback.present(Tr.t("desktopTools.layoutMenuAgain"));
            return;
        }
        if(!remove){page="widgets";return;}
        const remaining=widgets.filter((w,i)=>i!==widgetIndex);
        link.setOption("widgets",Board.replaceOutput(link.preferences.widgets,output,remaining));
        page="";
    }
    readonly property bool selecting:page==="screenshot" || page==="record"
    onSelectingChanged:if(selecting)feedback.clear()
    readonly property bool hideClipboard: link.conceals("clipboard", output)
    onHideClipboardChanged: {
        if (!hideClipboard) return;
        paste.stop();
        locate.stop();
        if (page === "clipboard") page = "";
    }
    property string clipboardTarget: ""
    function beginClipboard(): void {
        paste.stop();
        // Save the destination before the exclusive layer takes keyboard focus.
        const focused = link.windows.find(w => w.focused);
        clipboardTarget = link.umbriel ? (focused?.native_id ? "umbriel:" + focused.native_id : "")
                                       : (focused?.id ?? "");
    }
    property string page:""
    onPageChanged: {
        if (page) paste.stop();
        if (page === "screenshot") {
            canvas.clear();
            canvas.dragging = false;
            canvas.output = output;
            canvas.ink = link.preferences.shot_color || Tokens.accent;
            canvas.weight = link.preferences.shot_weight ?? 3;
            frozen.start();
        }
        else {
            frozen.cancel();
            canvas.clear();
            frozen.pointer = false;
        }
    }
    FrozenShot {
        id: frozen
        executable: tools.link.executable
        output: tools.output
        onWindowSaved: (path, index) => {
            recorder.finishImage(path, true);
            const hit = windows[index];
            canvas.windowPath = path;
            canvas.bounds = Qt.rect(hit.x, hit.y, hit.w, hit.h);
        }
        onSaved: (path, copy) => {
            tools.page = "";
            recorder.finishImage(path, copy);
        }
        onFailed: message => recorder.problem(message)
    }
    property string output:""
    LayerPlan { id: layerPlan; link: tools.link }
    readonly property var display: Quickshell.screens.find(s=>s.name===output) ?? null
    readonly property bool editing: page==="widgets"
    onDisplayChanged: if(!display)page=""
    function open(name:string,target:string):void {
        if(editing || !["tools","widgets","clipboard","screenshot","record"].includes(name))return;
        locate.stop();
        if (name === "clipboard" && link.conceals("clipboard", target || activeOutput)) {
            feedback.present(link.umbriel ? Tr.t("desktopTools.clipboardClipboard")
                                         : Tr.t("desktopTools.clipboardClipboardTime"));
            return;
        }
        widgetIndex=-1;
        origin=Qt.point(-1,-1);
        output=target || activeOutput;
        if(display)page=name;
    }
    // Wayland reports pointer coordinates only inside a mapped surface.
    // Listen for one enter, then unmap all probes before opening the card.
    function requestClipboard():void {
        if (editing) return;
        beginClipboard();
        // The last popup may have been on another display. Check after locating the pointer.
        page = "";
        locate.restart();
    }
    Timer {
        id: locate
        interval: 220
        onTriggered: tools.open("clipboard", "")
    }
    Variants {
        model: Quickshell.screens
        PanelWindow { // qmllint disable uncreatable-type
            id: probe
            required property var modelData
            screen: modelData
            visible: locate.running
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "hoshira-clipboard-locate"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            color: "transparent"
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    if (!locate.running) return;
                    const point = Qt.point(mouseX, mouseY);
                    tools.open("clipboard", probe.modelData.name);
                    tools.origin = point;
                }
            }
        }
    }
    Connections {
        target: tools.link
        function onUmbrielChanged(): void {
            paste.stop();
            tools.clipboardTarget = "";
        }
        function onReadyChanged(): void {
            if (!tools.link.ready) {
                paste.stop();
                tools.clipboardTarget = "";
            }
        }
        function onOpenTool(name:string,output:string){
            if (name === "clipboard" || name === "tools")
                tools.beginClipboard();
            tools.open(name,output);
        }
    }
    IpcHandler {
        target:"desktop"
        function widgets():void {tools.open("widgets","");}
        function clipboard():void {tools.requestClipboard();}
        function capture():void {screenshot();}
        function screenshot():void {
            if(!recorder.busy)tools.open("screenshot","");
        }
        function record():void {
            if(recorder.busy){recorder.stop();return;}
            if(!recorder.busy)tools.open("record","");
        }
        function open():void {
            tools.beginClipboard();
            tools.open("tools","");
        }
        function current():string {return tools.page;}
        function close():void {locate.stop();if(!tools.editing)tools.page="";}
    }
    Feedback {
        id: feedback
        screen: tools.display ?? Quickshell.screens[0] ?? null
        property string recordingPath: ""
        property int limitMb: 20
        function offer(path: string): void {
            const fileName = path.split("/").pop();
            if (!/\.(mkv|mp4|webm)$/.test(path) || recorder.compressing) {
                present(Tr.t("desktopTools.saved") + fileName);
                return;
            }
            recordingPath = path;
            limitMb = tools.link.preferences.attachment_limit_mb ?? 20;
            const lowQuality = recorder.seconds * 650 > limitMb * 8000;
            present(lowQuality ? Tr.t("desktopTools.videoSavedDetails") : Tr.t("desktopTools.saved") + fileName,
                Tr.t("desktopTools.until") + limitMb + Tr.t("desktopTools.megabytes"));
        }
        onActivated: {
            recorder.compress(recordingPath, limitMb);
            present(Tr.t("desktopTools.copying"));
        }
    }
    ClipboardService {
        id: clips
        link: tools.link
        executable: tools.link.executable
        onReadyChanged: if (!ready) paste.stop()
        onPasteSkipped: feedback.present(Tr.t("desktopTools.checkClipboardClipboard"))
    }
    // Let the exclusive layer unmap before checking the actual compositor focus.
    Timer {
        id: paste
        property real source: 0
        property string targetWindow: ""
        interval: 50
        onTriggered: {
            if (!tools.page && !locate.running && !overlay.visible && !tools.hideClipboard && tools.link.ready)
                clips.send({op:"paste", source:source, window:targetWindow});
        }
    }
    CaptureService {
        id:recorder
        onSavedPathChanged: if (savedPath && !copyRequested) feedback.offer(savedPath)
        onCompressionResult: message => feedback.present(message)
        executable:tools.link.executable
        onDismiss:if(tools.selecting)tools.page=""
        onCopyResult:success=>feedback.present(success?Tr.t("desktopTools.screenshot"):Tr.t("desktopTools.screenshotFailed"))
        onFailed: {
            if (tools.selecting) tools.page = "";
            feedback.present(recorder.status);
        }
    }
    GlassWindow {
        requestedVisible: recorder.countdown > 0
        screen: tools.display ?? Quickshell.screens[0] ?? null
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        normalNamespace: "hoshira-countdown"
        liquidRegion: Region { width: 120; height: 120; radius: 60 }
        color: "transparent"
        implicitWidth: 120
        implicitHeight: 120
        Rectangle {
            anchors.fill: parent
            radius: width/2
            color: Tokens.liquidGlass ? "transparent" : Qt.tint(Tokens.panel, Tokens.glass)
            Text {
                anchors.centerIn: parent
                id:countLabel
                text: String(recorder.countdown)
                font.family: Tokens.numberFont
                font.pixelSize: 64
                color: Tokens.text
                onTextChanged: if (!Tokens.reducedMotion) tick.restart()
                NumberAnimation { id:tick; target:countLabel; property:"scale"; from:0.72; to:1; duration:Tokens.revealMotion; easing.type:Easing.OutCubic }
            }
            TapHandler { onTapped:recorder.stop() }
        }
    }
    // Layer-shell surfaces belong to one output each. Translate a shared
    // desktop-sized scene into each viewport, keeping pointer grabs continuous.
    ShotState { id: canvas }
    readonly property var shotScreens: frozen.frame ? Quickshell.screens.filter(
        s => frozen.outputs.some(r => r.name === s.name)) : []
    Connections {
        target: Quickshell
        function onScreensChanged(): void {
            if (tools.page === "screenshot") tools.page = "";
        }
    }
    Variants {
        model: tools.shotScreens
        PanelWindow { // qmllint disable uncreatable-type
            id: sheet
            required property var modelData
            screen: modelData
            readonly property var area: frozen.outputs.find(r => r.name === modelData.name)
            visible: !!area && !!frozen.frame
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "hoshira-tools"
            WlrLayershell.keyboardFocus: visible && canvas.output === modelData.name
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: "transparent"
            RegionPicker {
                x: -viewport.x
                y: -viewport.y
                width: Math.max(1,...frozen.outputs.map(r => r.x+r.w))
                height: Math.max(1,...frozen.outputs.map(r => r.y+r.h))
                viewport: Qt.rect(sheet.area?.x ?? 0,sheet.area?.y ?? 0,sheet.area?.w ?? 0,sheet.area?.h ?? 0)
                video: false
                multiple: frozen.outputs.length > 1
                shared: canvas
                output: sheet.modelData.name
                executable: tools.link.executable
                canApplyAccent: tools.link.ready
                onApplyAccent: hex => {
                    tools.link.send({v:1, op:"set", key:"preferences", value:{accent:hex, auto_accent:false}});
                    tools.page = "";
                }
                wallpaperPath: tools.link.wallpapers[output] ?? tools.link.wallpapers["*"] ?? ""
                framePath: frozen.frame
                resultPath: frozen.result
                windows: frozen.windows
                pendingWindow: frozen.pickingWindow
                onCaptureWindow: index => frozen.captureWindow(index)
                onCommit: copy => frozen.commit(copy)
                onChangeOutput: name => canvas.output = name
                onDismiss: tools.page = ""
            }
        }
    }
    GlassWindow {
        id:overlay
        requestedVisible:!!tools.page && !!tools.display && tools.page !== "screenshot"
        screen:tools.display ?? Quickshell.screens[0] ?? null
        anchors {left:true;right:true;top:true;bottom:true}
        exclusionMode:ExclusionMode.Ignore
        WlrLayershell.layer:WlrLayer.Overlay
        normalNamespace: "hoshira-tools"
        component ToolRegion: Region {
            required property var surface
            x: Math.round(surface?.x ?? 0)
            y: Math.round((surface?.y ?? 0) + (surface?.lensOffset ?? 0))
            width: surface?.visible ? Math.round(surface.width) : 0
            height: surface?.visible ? Math.round(surface.height) : 0
            radius: Math.round(surface?.radius ?? 0)
        }
        liquidRegion: Region {
            WidgetGlassRegion { board: (editorLoader.item as WidgetEditor)?.previewBoard ?? null }
            ToolRegion { surface: card }
            ToolRegion { surface: (wallpaperLoader.item as WallpaperStrip)?.stripSurface }
            ToolRegion { surface: (wallpaperLoader.item as WallpaperStrip)?.layerSurface }
            ToolRegion { surface: (editorLoader.item as WidgetEditor)?.shelfSurface }
            ToolRegion { surface: (editorLoader.item as WidgetEditor)?.inspectorSurface }
        }
        WlrLayershell.keyboardFocus:visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        color:"transparent"
        MouseArea {
            anchors.fill:parent
            enabled:!tools.editing && !tools.selecting
            onClicked:tools.page=""
        }
        Loader {
            anchors.fill:parent
            active:tools.page === "record"
            focus:active
            sourceComponent:RegionPicker {
                video:true
                output:tools.output
                executable: tools.link.executable
                onChangeOutput: name => tools.output = name
                onDismiss:tools.page=""
                onAccept:(bounds,pointer,copyImage,delay)=>recorder.startRegion(video,tools.output,bounds,pointer,copyImage,delay,microphone,systemAudio)
            }
        }
        Loader {
            id:editorLoader
            objectName:"widgetEditorLoader"
            anchors.fill:parent
            active:tools.editing
            focus:active
            sourceComponent:WidgetEditor {
                status: tools.status
                initialIndex:tools.widgetIndex
                output:tools.output;link:tools.link;clock:tools.timeSource;weather:tools.weather;media:tools.media
                onDismiss:tools.page=""
            }
        }
        Loader {
            id: wallpaperLoader
            anchors.fill: parent
            active: tools.page === "wallpapers"
            focus: active
            sourceComponent: WallpaperStrip {
                plan: layerPlan
                link: tools.link
                output: tools.output
                onDismiss: tools.page = ""
                onFailed: message => {
                    tools.page = "";
                    feedback.present(message);
                }
            }
        }
        GlassWallpaper {
            id: lensSource
            visible: false
            anchors.fill: parent
            enabledSource: card.visible && Tokens.glassMaterial === "lens"
            path: tools.link.wallpapers[tools.output] ?? tools.link.wallpapers["*"] ?? ""
        }
        Glass {
            id:card
            wallpaper: lensSource
            border.width: !Tokens.liquidGlass && material === "classic" ? 1 : 0
            border.color: Qt.alpha(Tokens.accent, 0.16)
            visible:!!tools.page && !tools.editing && !tools.selecting && tools.page!=="wallpapers"
            focus:visible
            readonly property bool nearCursor: tools.page==="clipboard"
            readonly property bool atPointer:(tools.page==="tools" || nearCursor) && tools.origin.x>=0
            function place(position:real,limit:real,size:real):real {
                const end = limit-size-12;
                const start = nearCursor ? (position+12<=end ? position+12 : position-size-12) : position;
                return Math.max(12, Math.min(start,end));
            }
            x:atPointer ? place(tools.origin.x,parent.width,width) : (parent.width-width)/2
            y:atPointer ? place(tools.origin.y,parent.height,height) : (parent.height-height)/2
            width:Math.min(parent.width-24,tools.widgetMenu?302:tools.page==="tools"?390:414)
            height:Math.min(parent.height-24,tools.widgetMenu?186:tools.page==="tools"?302:462)
            radius: Tokens.corner(22)
            tint:Tokens.liquidGlass ? "transparent" : Qt.alpha(Tokens.tint,Math.max(0.86,Tokens.surfaceOpacity/100))
            Keys.onEscapePressed:tools.page=""
            onVisibleChanged:if(visible){forceActiveFocus();if(!Tokens.reducedMotion)reveal.restart();}
            NumberAnimation {id:reveal;target:card;property:"opacity";from:0;to:1;duration:Tokens.revealMotion}
            MouseArea {anchors.fill:parent}
            RowLayout {
                anchors {left:parent.left;right:parent.right;top:parent.top;margins:16}
                Text {
                    Layout.fillWidth:true
                    font.family:Tokens.headingFont;font.pixelSize:Tokens.title;font.weight:Font.DemiBold
                    color:Tokens.text
                    text:tools.widgetMenu?Tr.t("desktopTools.widget"):tools.page==="clipboard"?Tr.t("common.clipboard"):Tr.t("common.desktop")
                }
                ActionButton {
                    leadingGlyph: tools.page==="clipboard" && clips.ready ? "more" : "close"
                    Accessible.name: leadingGlyph==="more" ? Tr.t("desktopTools.actions") : Tr.t("common.close")
                    onClicked: {
                        if (leadingGlyph==="more") (cardLoader.item as ClipboardPanel)?.showActions();
                        else tools.page="";
                    }
                }
            }
            Loader {
                id:cardLoader
                anchors.fill:parent;anchors.margins:20;anchors.topMargin:60
                active:card.visible && !(card.nearCursor && tools.hideClipboard)
                focus:true
                sourceComponent:tools.widgetMenu?widgetActions:tools.page==="clipboard"?clipView:menu
            }
        }
    }
    Component {
        id:clipView
        ClipboardPanel {
            id: clipPanel
            clipboard: clips
            readonly property string targetWindow: tools.clipboardTarget
            onTargetWindowChanged: copyToken = ({})
            onSelected: source => {
                if (source && clipPanel.targetWindow && tools.page === "clipboard") {
                    paste.targetWindow = clipPanel.targetWindow;
                    paste.source = source;
                    paste.restart();
                } else feedback.present(Tr.t("desktopTools.copiedClipboardClipboard"));
            }
            shown: true
            previewLeft: card.x > overlay.width - card.x - card.width
            sideSpace: (previewLeft ? card.x : overlay.width - card.x - card.width) - 24
            onDismiss: tools.page = ""
        }
    }
    Component {
        id:widgetActions
        ColumnLayout {
            enabled:tools.link.ready
            ActionButton {
                text:Tr.t("desktopTools.editWidget");leadingGlyph:"edit"
                Layout.fillWidth:true;Layout.fillHeight:true
                onClicked:tools.widgetAction(false)
            }
            ActionButton {
                property bool confirm:false
                text:confirm?Tr.t("common.confirmDelete"):Tr.t("common.deleteWidget");leadingGlyph:"trash"
                Layout.fillWidth:true;Layout.fillHeight:true
                onClicked:{
                    if(!confirm && tools.widgets[tools.widgetIndex]?.kind==="note" && tools.widgets[tools.widgetIndex]?.text) confirm=true;
                    else tools.widgetAction(true);
                }
            }
        }
    }
    Component {
        id:menu
        ColumnLayout {
            spacing:8
            Repeater {
                model:[["widgets",Tr.t("desktopTools.widgets"),"modules"],["wallpapers",Tr.t("common.wallpapers"),"wallpaper"],["clipboard",Tr.t("common.clipboard"),"clipboard"],["settings",Tr.t("common.settings"),"settings"]]
                ActionButton {
                    required property var modelData
                    Layout.fillWidth:true;Layout.fillHeight:true
                    enabled:modelData[0]!=="clipboard" || !tools.hideClipboard
                    text:modelData[1];leadingGlyph:modelData[2];trailingGlyph:"next"
                    onClicked:{
                        if(modelData[0]==="settings"){tools.page="";tools.link.openSettings();}
                        else tools.page=modelData[0];
                    }
                }
            }
        }
    }
}
