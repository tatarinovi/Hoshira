pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"

// Still images are frozen before mapping. Video starts after unmapping.
FocusScope {
    property string executable: ""
    id: picker
    required property bool video
    required property string output
    property string framePath
    property string resultPath
    property string shotColor: ""
    property int shotWeight: 3
    property bool canApplyAccent: false
    signal applyAccent(string hex)
    signal commit(bool copy)
    function startPicking(): void {
        if (!video && !drag.pressed && frozenImage.status === Image.Ready)
            colors.active = true;
    }
    signal dismiss()
    Image {
        id: frozenImage
        anchors.fill: parent
        cache: false
        source: picker.framePath ? "file://" + picker.framePath : ""
    }
    property bool windowAvailable: false
    signal captureWindow()
    signal changeOutput(string name)
    signal accept(var bounds,bool pointer,bool copyImage,int delay)
    property bool microphone:false
    property bool systemAudio:false
    property bool pointer:false
    property bool copyImage:true
    property int delay:0
    property rect selection:Qt.rect(0,0,0,0)
    readonly property bool ready:selection.width>=16 && selection.height>=16
    readonly property color stroke:video ? Tokens.warning : Tokens.accent
    readonly property var screens:Quickshell.screens.map(s=>s.name)
    function inside(x:real,y:real):bool {
        return x>=selection.x && x<=selection.right && y>=selection.y && y<=selection.bottom;
    }
    function reset():void {colors.active = false;selection=Qt.rect(0,0,0,0);}
    function full():void {selection=Qt.rect(0,0,width,height);}
    function confirm():void {
        if (!video) { if (editor.active) (editor.item as ShotEditor).save(copyImage); return; }
        if(ready && !drag.pressed)
            accept([selection.x,selection.y,selection.width,selection.height,width,height],pointer,!video && copyImage,delay);
    }
    function cycle():void {
        if(screens.length>1)changeOutput(screens[(screens.indexOf(output)+1)%screens.length]);
    }
    onOutputChanged:reset()
    onWidthChanged:reset()
    onHeightChanged:reset()
    Component.onCompleted:forceActiveFocus()
    Keys.onEscapePressed:dismiss()
    function activate(): void {
        const target = picker.Window.window?.activeFocusItem;
        if (target instanceof ActionButton) {
            if (target.enabled && target.visible) target.click();
        } else if (target === picker || target === editor.item) confirm();
    }
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) activate(); }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) activate(); }
    Keys.onPressed:e=>{
        if (editor.active && (editor.item as ShotEditor).shortcut(e)) { e.accepted=true; return; }
        if (!video && (e.key === Qt.Key_I || e.text.toLowerCase() === "ш")) startPicking();
        else if(e.key===Qt.Key_F)full();
        else if(e.key===Qt.Key_Tab && (e.modifiers & Qt.ControlModifier) && screens.length > 1)cycle();
        else if(e.key===Qt.Key_Backspace)reset();
        else if(ready && [Qt.Key_Left,Qt.Key_Right,Qt.Key_Up,Qt.Key_Down].includes(e.key)) {
            const step=(e.modifiers&Qt.ShiftModifier)?10:1;
            const x=selection.x+(e.key===Qt.Key_Right?step:e.key===Qt.Key_Left?-step:0);
            const y=selection.y+(e.key===Qt.Key_Down?step:e.key===Qt.Key_Up?-step:0);
            selection=Qt.rect(Math.max(0,Math.min(width-selection.width,x)),Math.max(0,Math.min(height-selection.height,y)),selection.width,selection.height);
        } else return;
        e.accepted=true;
    }
    component Shade:Rectangle {visible:!colors.active;color:Tokens.scrim}
    Shade {width:parent.width;height:picker.selection.y}
    Shade {width:parent.width;y:picker.selection.bottom;height:parent.height-y}
    Shade {y:picker.selection.y;width:picker.selection.x;height:picker.selection.height}
    Shade {x:picker.selection.right;y:picker.selection.y;width:parent.width-x;height:picker.selection.height}
    Rectangle {
        visible:!colors.active && picker.selection.width>0 && picker.selection.height>0
        x:picker.selection.x-1;y:picker.selection.y-1
        width:picker.selection.width+2;height:picker.selection.height+2
        color:"transparent";border.color:picker.stroke
        Repeater {
            model:4
            Rectangle {
                required property int index
                x:(index%2?parent.width:0)-5;y:(index>1?parent.height:0)-5
                width:10;height:10;radius:3;color:picker.stroke
            }
        }
        PopupSurface {
            x:Math.max(-parent.x,Math.min(0,picker.width-parent.x-width))
            y:parent.y>38?-36:8;width:dimensions.implicitWidth+20;height:26
            Text {
                id:dimensions;anchors.centerIn:parent
                text:picker.selection.width+" × "+picker.selection.height
                font.family:Tokens.numberFont;font.pixelSize:Tokens.caption;color:Tokens.text
            }
        }
    }
    MouseArea {
        id:drag
        anchors.fill:parent
        acceptedButtons:Qt.LeftButton|Qt.RightButton
        hoverEnabled:true
        property point start
        property rect original
        property bool moving:false
        cursorShape:picker.ready && picker.inside(mouseX,mouseY) ? Qt.SizeAllCursor : Qt.CrossCursor
        onPressed:e=>{
            if(e.button===Qt.RightButton){picker.dismiss();return;}
            picker.forceActiveFocus();
            start=Qt.point(Math.round(e.x),Math.round(e.y));
            original=picker.selection;
            const nearX=Math.abs(start.x-original.x)<14 || Math.abs(start.x-original.right)<14;
            const nearY=Math.abs(start.y-original.y)<14 || Math.abs(start.y-original.bottom)<14;
            moving=picker.ready && picker.inside(start.x,start.y) && !(nearX && nearY);
            if(picker.ready && nearX && nearY)
                start=Qt.point(Math.abs(start.x-original.x)<14?original.right:original.x,Math.abs(start.y-original.y)<14?original.bottom:original.y);
            else if(!moving)picker.reset();
        }
        onPositionChanged:e=>{
            if(!pressed)return;
            const px=Math.round(Math.max(0,Math.min(width,e.x)));
            const py=Math.round(Math.max(0,Math.min(height,e.y)));
            if(moving)picker.selection=Qt.rect(Math.max(0,Math.min(width-original.width,original.x+px-start.x)),Math.max(0,Math.min(height-original.height,original.y+py-start.y)),original.width,original.height);
            else picker.selection=Qt.rect(Math.min(start.x,px),Math.min(start.y,py),Math.abs(px-start.x),Math.abs(py-start.y));
        }
        onReleased:if(!picker.ready)picker.reset()
        onDoubleClicked:if(picker.ready)Qt.callLater(picker.confirm)
    }
    PopupSurface {
        id:panel
        visible:!colors.active && !drag.pressed && (picker.video || !picker.ready)
        width:Math.min(picker.width-20,620)
        height:body.implicitHeight+26
        x:Math.max(10,Math.min(picker.width-width-10,(picker.ready?picker.selection.x+picker.selection.width/2:picker.width/2)-width/2))
        y:!picker.ready ? picker.height-height-24 : picker.selection.bottom+height+26<picker.height ? picker.selection.bottom+14 : picker.selection.y>height+52 ? picker.selection.y-height-48 : picker.height-height-14
        MouseArea {anchors.fill:parent}
        ColumnLayout {
            id:body
            anchors.centerIn:parent;width:parent.width-28;spacing:9
            RowLayout {
                Glyph {kind:picker.video?"record":"capture";ink:picker.stroke;size:20}
                Text {
                    Layout.fillWidth:true
                    font.family:Tokens.headingFont;font.weight:Font.DemiBold;font.pixelSize:Tokens.body;color:Tokens.text
                    text: picker.video ? Tr.t("regionPicker.recordingArea") : Tr.t("regionPicker.screenshotArea")
                    elide:Text.ElideRight
                }
                ActionButton {
                    id: outputButton
                    text: picker.output
                    visible: picker.screens.length > 1
                    Layout.maximumWidth: panel.width * 0.36
                    leadingGlyph: "monitor"
                    Accessible.description: Tr.t("regionPicker.nextScreenCtrlTab")
                    onClicked: picker.cycle()
                    Hint { showing: outputButton.hovered || outputButton.visualFocus; text: outputButton.Accessible.description }
                }
                ActionButton {leadingGlyph:"close";Accessible.name:Tr.t("common.close");onClicked:picker.dismiss()}
            }
            Text {
                Layout.fillWidth: true
                visible: !picker.ready
                text: Tr.t("regionPicker.selectRegion")
                color: Tokens.muted
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.label
                wrapMode: Text.Wrap
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                visible: picker.video
                ActionButton {text:Tr.t("common.microphone");leadingGlyph:"mic";Accessible.role:Accessible.CheckBox;selected:picker.microphone;onClicked:picker.microphone=!picker.microphone}
                ActionButton {text:Tr.t("regionPicker.systemSound");leadingGlyph:"sound";Accessible.role:Accessible.CheckBox;selected:picker.systemAudio;onClicked:picker.systemAudio=!picker.systemAudio}
            }
            Flow {
                Layout.fillWidth:true;spacing:6
                ActionButton {text:picker.ready?Tr.t("regionPicker.retry"):Tr.t("common.wholeScreen");onClicked:picker.ready?picker.reset():picker.full()}
                ActionButton {
                    visible: !picker.video && picker.windowAvailable
                    text: Tr.t("common.window")
                    onClicked: picker.captureWindow()
                }
                ActionButton {visible:!picker.video;text:Tr.t("common.eyedropper");onClicked:picker.startPicking()}
                ActionButton {visible:picker.video;text:Tr.t("common.cursor");Accessible.role:Accessible.CheckBox;selected:picker.pointer;onClicked:picker.pointer=!picker.pointer}
                ActionButton {visible:picker.video;Accessible.role:Accessible.CheckBox;selected:picker.delay>0;text:picker.delay?Tr.t("regionPicker.countdown"):Tr.t("regionPicker.without");onClicked:picker.delay=picker.delay?0:3}
                ActionButton {
                    visible:picker.video
                    text:Tr.t("regionPicker.startRecording")
                    enabled:picker.ready;selected:true;trailingGlyph:"enter"
                    onClicked:picker.confirm()
                }
            }
        }
    }

    Loader {
        id: editor
        anchors.fill: parent
        active: !picker.video && picker.ready && !drag.pressed
        visible: !colors.active
        focus: active && visible
        sourceComponent: ShotEditor {
            executable: picker.executable
            selection: picker.selection
            ink: picker.shotColor || Tokens.accent
            weight: picker.shotWeight
            frame: frozenImage
            resultPath: picker.resultPath
            onPickColor: picker.startPicking()
            onCommit: copy => picker.commit(copy)
            onReset: picker.reset()
            onDismiss: picker.dismiss()
        }
    }
    Loader {
        id: colors
        anchors.fill: parent
        active: false
        focus: active
        sourceComponent: ShotPicker {
            frame: frozenImage
            canApply: picker.canApplyAccent
            onCopied: picker.dismiss()
            onApplyAccent: hex => picker.applyAccent(hex)
            onBack: {
                colors.active = false;
                if (editor.item) (editor.item as ShotEditor).forceActiveFocus();
                else picker.forceActiveFocus();
            }
        }
    }
}
