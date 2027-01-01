pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// Shared by the Wayland lock surface and the Qt 6 greeter. Only the host
// performs authentication. There is no password property on this component.
FocusScope {
    id: view
    property url wallpaper
    property url avatar
    property string username: ""
    property color accent: "#a8e6d2"
    property bool materialStyle: false
    property color fieldInk: "white"
    property color tint: "#242d3b"
    property string statusText: ""
    property string layoutLabel: ""
    property bool busy: false
    property bool canSubmit: true
    property bool changeUser: false
    property string uiFamily: "Onest"
    property string numberFamily: "Inter"
    property date now: new Date()
    property real unit: Math.max(0.58, Math.min(1.7, width / 1440, height / 850))
    signal submitted(string password)
    signal switchLayout()
    signal chooseUser()
    // Deliver Qt key events directly, without mirroring any input text.
    function forwardKeysFrom(surface: Item): void {
        surface.Keys.forwardTo = [password];
    }
    function reset(): void {
        password.clear();
        password.forceActiveFocus();
    }
    function submit(): void {
        if (busy || !canSubmit || !password.length) return;
        submitted(password.text);
        password.clear();
    }
    onBusyChanged: if (!busy) password.forceActiveFocus()
    onUsernameChanged: password.clear()
    onVisibleChanged: if (!visible) password.clear()
    focus: true
    Timer { interval: 1000; repeat: true; running: view.visible; onTriggered: view.now = new Date() }
    Rectangle { anchors.fill: parent; color: "#162634" }
    Image {
        anchors.fill: parent
        source: view.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize: Qt.size(Math.max(1,width),Math.max(1,height))
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#6508101e" }
            GradientStop { position: 0.48; color: "#2108101e" }
            GradientStop { position: 1; color: "#7508101e" }
        }
    }
    component Caption: Text {
        textFormat: Text.PlainText
        font.family: view.uiFamily
        font.pixelSize: 22 * view.unit
        color: "white"
        style: Text.Raised
        styleColor: "#62000000"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: view.height * 0.105
        Caption {
            anchors.horizontalCenter: parent.horizontalCenter
            font.family: view.numberFamily
            font.weight: Font.ExtraLight
            font.pixelSize: 128 * view.unit
            text: Qt.formatTime(view.now, "HH:mm")
        }
        Caption {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: 29 * view.unit
            text: {
                const d = Qt.locale(Tr.localeName).toString(view.now, "dddd, d MMMM");
                return d.charAt(0).toUpperCase()+d.slice(1);
            }
        }
    }
    Column {
        id: form
        width: Math.min(view.width - 32, 362 * view.unit)
        anchors.horizontalCenter: parent.horizontalCenter
        y: view.height * 0.51
        spacing: 13 * view.unit
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 110 * view.unit
            height: width
            Rectangle {
                id: mask
                anchors.fill: parent
                radius: width/2
                color: "#ffffffff"
                visible: false
                layer.enabled: portrait.status === Image.Ready
            }
            Rectangle {
                anchors.fill: parent
                radius: width/2
                color: "#550e1c2b"
                border.color: "#65ffffff"
                Caption {
                    anchors.centerIn: parent
                    text: view.username.slice(0,1).toUpperCase()
                    font.pixelSize: 44 * view.unit
                }
            }
            Image {
                id: portrait
                anchors.fill: parent
                source: view.avatar
                sourceSize: Qt.size(256,256)
                fillMode: Image.PreserveAspectCrop
                cache: false
                readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
                visible: status === Image.Ready && !software
                layer.enabled: visible
                layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; autoPaddingEnabled: false }
            }
            Canvas {
                anchors.fill: parent
                visible: portrait.software && portrait.status === Image.Ready
                onVisibleChanged: if (visible) loadImage(view.avatar)
                onImageLoaded: requestPaint()
                Component.onCompleted: if (visible) loadImage(view.avatar)
                onPaint: {
                    if (!visible || !isImageLoaded(view.avatar)) return;
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.beginPath();
                    ctx.arc(width/2, height/2, width/2, 0, Math.PI*2);
                    ctx.clip();
                    const size = portrait.sourceSize;
                    const scale = width / Math.max(1, Math.min(size.width,size.height));
                    const w = size.width * scale, h = size.height * scale;
                    ctx.drawImage(view.avatar, (width-w)/2, (height-h)/2, w, h);
                }
            }
            TapHandler { enabled: view.changeUser; onTapped: view.chooseUser() }
        }
        Caption {
            width: parent.width
            text: view.username || (view.changeUser ? Tr.t("authView.chooseUser") : "")
            font.weight: Font.DemiBold
            font.letterSpacing: 0.1 * view.unit
            Accessible.role: view.changeUser ? Accessible.Button : Accessible.StaticText
            Accessible.name: view.changeUser ? view.username + Tr.t("authView.changeUser") : view.username
            Accessible.onPressAction: if (view.changeUser) view.chooseUser()
            HoverHandler { enabled: view.changeUser; cursorShape: Qt.PointingHandCursor }
            elide: Text.ElideRight
            font.pixelSize: Math.max(16, 23 * view.unit)
            TapHandler { enabled: view.changeUser; onTapped: view.chooseUser() }
        }
        Rectangle {
            visible: !view.changeUser || !!view.username
            width: form.width
            height: Math.max(38, 51 * view.unit)
            radius: height/2
            color: view.materialStyle ? view.tint : Qt.tint("#cf142231", Qt.alpha(view.tint, 0.19))
            border.color: password.activeFocus ? Qt.alpha(view.accent,0.86) : "#70ffffff"
            TextInput {
                id: password
                focus: true
                anchors.left: parent.left
                anchors.leftMargin: parent.height * 0.43
                anchors.right: submitButton.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                font.family: view.uiFamily
                font.pixelSize: Math.max(14,19 * view.unit)
                color: view.fieldInk
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                maximumLength: 1024
                clip: true
                readOnly: view.busy || !view.canSubmit
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                Accessible.name: Tr.t("common.password")
                onAccepted: view.submit()
                Keys.onEscapePressed: clear()
                Caption {
                    x: 3
                    height: parent.height
                    visible: !password.length
                    font: password.font
                    color: view.materialStyle ? view.fieldInk : "#c5ffffff"
                    text: view.busy ? Tr.t("common.check") : Tr.t("common.password")
                }
            }
            Rectangle {
                id: submitButton
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height - 12
                width: height
                radius: width/2
                color: view.accent
                Accessible.role: Accessible.Button
                Accessible.name: Tr.t("common.signIn")
                Accessible.onPressAction: view.submit()
                Shape {
                    width: 24
                    height: 24
                    anchors.centerIn: parent
                    scale: submitButton.width / 41
                    ShapePath {
                        strokeColor: view.accent.hslLightness > 0.56 ? "#111923" : "white"
                        strokeWidth: 1.8
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        fillColor: "transparent"
                        PathSvg { path: "M4 12 H20 M13 5 L20 12 L13 19" }
                    }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: view.submit() }
            }
        }
        Caption {
            width: form.width
            text: view.statusText
            font.pixelSize: Math.max(12, 15 * view.unit)
            wrapMode: Text.Wrap
        }
    }
    Caption {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 25 * view.unit
        text: view.layoutLabel
        font.pixelSize: 17 * view.unit
        TapHandler { onTapped: view.switchLayout() }
    }
}
