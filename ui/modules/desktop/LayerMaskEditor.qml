pragma ComponentBehavior: Bound
import QtQuick
import "../../services"
import "../../design"
import "../../i18n/Tr.js" as Tr
import "MaskPath.js" as PathOps

FocusScope {
    id: editor
    required property var layers
    signal dismiss()
    property string tool: "brush"
    property bool feather: true
    property bool subtract: false
    property bool confirm: false
    property var actions: []
    property var future: []
    property var current: null
    readonly property int lastReset: actions.map(a => a.tool).lastIndexOf("reset")
    readonly property string base: lastReset >= 0 ? session.automatic : session.originalToken
    readonly property bool editable: session.ready && !confirm && front.status === Image.Ready && photo.status === Image.Ready
    readonly property bool error: session.failed || front.status === Image.Error || photo.status === Image.Error
    function cancel(): void {
        if (current) { current = null; tint.requestPaint(); }
        else if (session.busy) session.abort();
        else if (actions.length) confirm = !confirm;
        else session.abort();
    }
    function commit(action: var): void {
        actions = actions.concat([action]);
        future = [];
    }
    function undo(): void {
        if (!editable || current || !actions.length) return;
        future = future.concat(actions[actions.length-1]);
        actions = actions.slice(0,-1);
    }
    function redo(): void {
        if (!editable || current || !future.length) return;
        actions = actions.concat(future[future.length-1]);
        future = future.slice(0,-1);
    }
    function save(): void {
        if (editable && !current && actions.length)
            session.launch(JSON.stringify({reset:lastReset >= 0, strokes:actions.slice(lastReset+1)}));
    }
    onActionsChanged: tint.requestPaint()
    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: event => {
        if (event.matches(StandardKey.Undo)) undo();
        else if (event.matches(StandardKey.Redo)) redo();
        else if (event.matches(StandardKey.Save)) save();
        else if (event.key === Qt.Key_Escape) cancel();
        else if ([Qt.Key_Return,Qt.Key_Enter,Qt.Key_Left,Qt.Key_Right].indexOf(event.key) < 0) return;
        event.accepted = true;
    }
    LayerMaskSession {
        id: session
        layers: editor.layers
        onDismissed: editor.dismiss()
    }
    Rectangle { anchors.fill: parent; color: Tokens.panel }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: event => event.accepted = true }

    // Preview the same centred cover crop as LayerFront, scaled down as a whole.
    // All stored points are relative to the original image, never to its visible crop.
    Item {
        id: crop
        objectName: "maskViewport"
        readonly property real fit: Math.max(.01, Math.min(1, (editor.height-tools.height-36)/Math.max(1,editor.height)))
        width: editor.width * fit
        height: editor.height * fit
        anchors.horizontalCenter: parent.horizontalCenter
        y: 12
        clip: true
        readonly property real scaleToFit: Math.max(width/Math.max(1,session.imageWidth),height/Math.max(1,session.imageHeight))
        Image {
            id: photo
            anchors.centerIn: parent
            width: session.imageWidth * crop.scaleToFit
            height: session.imageHeight * crop.scaleToFit
            autoTransform: true
            asynchronous: true
            sourceSize: Qt.size(Math.ceil(width),Math.ceil(height))
            source: session.imageWidth ? "file://" + session.sourcePath.split("/").map(encodeURIComponent).join("/") : ""
        }
        Image {
            id: front
            visible: false
            asynchronous: true
            sourceSize: Qt.size(Math.ceil(photo.width),Math.ceil(photo.height))
            source: session.imageWidth ? "file://" + editor.layers.root.split("/").map(encodeURIComponent).join("/")
                + "/" + editor.base + "/front.png" : ""
            onStatusChanged: tint.requestPaint()
        }
        Canvas {
            id: tint
            anchors.fill: parent
            opacity: 0.54
            onAvailableChanged: if (available) requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (front.status !== Image.Ready || !photo.width) return;
                ctx.translate(photo.x,photo.y);
                ctx.drawImage(front,0,0,photo.width,photo.height);
                ctx.globalCompositeOperation = "source-in";
                ctx.fillStyle = "#00dec2";
                ctx.fillRect(0,0,photo.width,photo.height);
                for (let i=editor.lastReset+1;i<editor.actions.length;++i)
                    PathOps.stroke(ctx,editor.actions[i],photo.width,photo.height,false,"#00dec2");
                if (editor.current)
                    PathOps.stroke(ctx,editor.current,photo.width,photo.height,editor.tool === "lasso","#00dec2");
            }
        }
        MouseArea {
            id: input
            objectName: "maskInput"
            anchors.fill: parent
            hoverEnabled: true
            enabled: editor.editable
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.CrossCursor
            function pointAt(event: var, step: real): void {
                PathOps.append(editor.current.points,event.x-photo.x,event.y-photo.y,photo.width,photo.height,step);
                tint.requestPaint();
            }
            onPressed: event => {
                editor.current = {tool:editor.tool === "lasso" ? "lasso" : "brush",
                    erase:event.button === Qt.RightButton || editor.tool === "erase" || (editor.tool === "lasso" && editor.subtract),
                    radius:Math.min(1,diameter.value/2/Math.min(photo.width,photo.height)),
                    smooth:editor.feather, points:[]};
                pointAt(event,0);
            }
            onPositionChanged: event => {
                if (editor.current) pointAt(event,editor.tool === "lasso" ? 2 : 1);
            }
            onCanceled: { editor.current = null; tint.requestPaint(); }
            onReleased: event => {
                if (!editor.current) return;
                pointAt(event,.25);
                const op = editor.current;
                editor.current = null;
                if (op.tool === "lasso") {
                    if (op.points.length < 3) { tint.requestPaint(); return; }
                    if (op.smooth) op.points = PathOps.smoothClosed(op.points);
                }
                editor.commit(op);
            }
        }
        Rectangle {
            visible: input.containsMouse && editor.tool !== "lasso" && editor.editable
            width: diameter.value; height: width; radius: width/2
            x: input.mouseX - radius; y: input.mouseY - radius
            color: "transparent"
            border.color: "white"
            Rectangle {
                anchors.fill: parent; anchors.margins: 1
                color: "transparent"; radius: width/2; border.color: "black"
            }
        }
    }

    component Label: Text {
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        color: Tokens.text
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
    }
    Column {
        id: tools
        width: parent.width - 32
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        spacing: 6
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            color: editor.error ? Tokens.warning : Tokens.muted
            wrapMode: Text.Wrap
            text: editor.error ? Tr.t("maskEditor.error") : editor.confirm ? Tr.t("settingsWindow.cancel")
                : session.busy ? Tr.t("common.loading") : Tr.t("maskEditor.hint")
        }
        Flow {
            visible: !editor.confirm
            width: parent.width
            x: Math.max(0,(parent.width-childrenRect.width)/2)
            spacing: 6
            Repeater {
                model: [["brush",Tr.t("maskEditor.brush")],["erase",Tr.t("maskEditor.erase")],["lasso",Tr.t("maskEditor.lasso")]]
                ActionButton {
                    required property var modelData
                    objectName: "mask-" + modelData[0]
                    text: modelData[1]
                    selected: editor.tool === modelData[0]
                    onClicked: editor.tool = modelData[0]
                }
            }
            Item {
                width: 200
                height: apply.height
                LevelSlider {
                    id: diameter
                    visible: editor.tool !== "lasso"
                    height: parent.height
                    from: 2; to: 140; stepSize: 1; value: 38
                    Accessible.name: Tr.t("common.size")
                }
                Label {
                    visible: diameter.visible
                    text: Math.round(diameter.value) + " px"
                    height: parent.height
                    anchors.right: parent.right
                    width: 54
                }
                ActionButton {
                    visible: editor.tool === "lasso"
                    anchors.centerIn: parent
                    text: Tr.t("maskEditor.subtract")
                    selected: editor.subtract
                    onClicked: editor.subtract = !editor.subtract
                }
            }
            ActionButton {
                text: Tr.t("maskEditor.smooth")
                selected: editor.feather
                onClicked: editor.feather = !editor.feather
            }
            ActionButton { objectName: "maskUndo"; leadingGlyph: "shot_undo"; Accessible.name: Tr.t("widgetEditor.cancel"); enabled: editor.editable && editor.actions.length > 0; onClicked: editor.undo() }
            ActionButton {
                objectName: "maskRedo"
                Accessible.name: Tr.t("widgetEditor.retry")
                enabled: editor.editable && editor.future.length > 0
                onClicked: editor.redo()
                contentItem: Glyph { id: redoGlyph; kind: "shot_undo"; ink: Tokens.text; size: 18; transform: Scale { origin.x: redoGlyph.width/2; xScale: -1 } }
            }
            ActionButton {
                objectName: "maskReset"
                text: Tr.t("maskEditor.reset")
                enabled: editor.editable && (editor.base !== session.automatic || editor.actions.length > editor.lastReset+1)
                onClicked: editor.commit({tool:"reset"})
            }
            ActionButton { text: Tr.t("common.cancel"); enabled: !session.awaiting; onClicked: editor.cancel() }
            ActionButton {
                id: apply
                objectName: "maskSave"
                selected: true
                text: Tr.t("common.save")
                enabled: editor.editable && editor.actions.length > 0
                onClicked: editor.save()
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: editor.confirm
            spacing: 8
            ActionButton { text: Tr.t("common.back"); onClicked: editor.confirm = false }
            ActionButton { text: Tr.t("maskEditor.discard"); onClicked: session.abort() }
        }
    }
}
