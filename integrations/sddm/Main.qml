import "auth" as Auth
import "i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Shapes

Rectangle {
    id: greeter
    width: 1440
    height: 900
    color: "#162634"
    readonly property url shared: "file:///var/lib/hoshira-login/share/"
    property bool waiting: false
    property string failure: ""
    FontLoader { id: onest; source: "Onest.ttf" }
    FontLoader { id: inter; source: "Inter.ttf" }
    // Read exactly two pixels. The session can supply data, never QML or scripts.
    Canvas {
        id: colors
        width: 2; height: 1
        opacity: 0
        readonly property url path: greeter.shared + "palette.ppm"
        Component.onCompleted: loadImage(path)
        onImageLoaded: requestPaint()
        onPaint: {
            if (!isImageLoaded(path)) return;
            const ctx = getContext("2d");
            ctx.drawImage(path, 0, 0, 2, 1);
            const rgb = ctx.getImageData(0,0,2,1).data;
            form.accent = Qt.rgba(rgb[0]/255,rgb[1]/255,rgb[2]/255,1);
            form.tint = Qt.rgba(rgb[4]/255,rgb[5]/255,rgb[6]/255,1);
        }
    }
    Connections {
        target: sddm
        function onLoginFailed() {
            greeter.waiting = false;
            greeter.failure = Tr.t("main.checkNamePassword");
            form.reset();
        }
    }
    // The last user can be empty in test mode and before the first login.
    ComboBox {
        id: accounts
        visible: false
        model: userModel
        textRole: "name"
    }
    Auth.AuthView {
        id: form
        anchors.fill: parent
        wallpaper: greeter.shared + "background"
        avatar: /^[a-zA-Z0-9._-]+$/.test(username) && username !== "." && username !== ".."
            ? "file:///var/lib/AccountsService/icons/" + username : ""
        uiFamily: onest.name || "sans-serif"
        numberFamily: inter.name || "sans-serif"
        readonly property real scaleBasis: Math.min(width / 1920, height / 1080)
        unit: Math.max(0.74, Math.min(1.04, 0.88 * Math.sqrt(scaleBasis)))
        username: userModel.lastUser || (accounts.count ? accounts.textAt(0) : "")
        changeUser: !busy
        statusText: greeter.failure
        busy: greeter.waiting
        canSubmit: !!username && sessions.currentIndex >= 0
        layoutLabel: keyboard.layouts.length ? keyboard.layouts[keyboard.currentLayout]?.shortName?.toUpperCase() ?? "" : ""
        onSwitchLayout: if (keyboard.layouts.length > 1) keyboard.currentLayout = (keyboard.currentLayout+1)%keyboard.layouts.length
        onChooseUser: userPopup.open()
        onSubmitted: password => {
            if (busy || !canSubmit) return;
            greeter.waiting = true;
            greeter.failure = "";
            sddm.login(username, password, sessions.currentIndex);
        }
        Component.onCompleted: Qt.callLater(reset)
    }
    Popup {
        id: userPopup
        anchors.centerIn: parent
        modal: true
        focus: true
        padding: 18
        onOpened: {
            userField.text = form.username;
            userField.selectAll();
            userField.forceActiveFocus();
        }
        onClosed: form.reset()
        background: Rectangle { radius:18; color:"#e81b2733" }
        contentItem: TextField {
            id: userField
            implicitWidth: 280
            placeholderText: Tr.t("main.nameUser")
            onAccepted: {
                if (!text.trim()) return;
                form.username = text.trim();
                greeter.failure = "";
                userPopup.close();
            }
        }
    }
    Shortcut { sequence:"Ctrl+U"; enabled:!form.busy; onActivated:userPopup.open() }
    Basic.ComboBox {
        id: sessions
        objectName: "sessionSelector"
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 20 * form.unit
        anchors.bottomMargin: 19 * form.unit
        width: Math.round(228 * form.unit)
        height: Math.max(34, Math.round(40 * form.unit))
        leftPadding: 14
        rightPadding: 36
        font.family: form.uiFamily
        font.pixelSize: Math.max(14, Math.round(16 * form.unit))
        enabled: !form.busy && count > 0
        model: sessionModel
        textRole: "name"
        Component.onCompleted: currentIndex = count ? (sessionModel.lastIndex >= 0 && sessionModel.lastIndex < count ? sessionModel.lastIndex : 0) : -1
        background: Rectangle {
            radius: height / 2
            color: sessions.hovered || sessions.down ? "#dd233646" : "#b3142331"
            border.width: sessions.visualFocus ? 1 : 0
            border.color: form.accent
        }
        contentItem: Text {
            text: sessions.count ? sessions.displayText : Tr.t("main.noSessions")
            color: "white"
            font: sessions.font
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        indicator: Shape {
            x: sessions.width - 26
            y: Math.round((sessions.height - height) / 2)
            width: 10
            height: 6
            rotation: sessions.popup.visible ? 180 : 0
            ShapePath {
                strokeColor: "white"
                strokeWidth: 1.6
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                startX: 0; startY: 5
                PathLine { x: 5; y: 0 }
                PathLine { x: 10; y: 5 }
            }
        }
        delegate: Basic.ItemDelegate {
            id: row
            required property int index
            width: sessionList.width
            height: sessions.height
            highlighted: sessions.highlightedIndex === index
            leftPadding: 10
            rightPadding: 24
            contentItem: Text {
                text: sessions.textAt(row.index)
                font: sessions.font
                color: "white"
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            background: Rectangle {
                radius: 10
                color: row.highlighted ? Qt.alpha(form.accent, 0.32) : "transparent"
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7; height: 7; radius: 4
                    visible: row.index === sessions.currentIndex
                    color: form.accent
                }
            }
        }
        popup: Basic.Popup {
            y: -height - 6
            width: sessions.width
            height: Math.min(sessions.count * sessions.height + 2 * padding, sessions.y - 16)
            padding: 5
            onClosed: form.forceActiveFocus()
            background: Rectangle { radius: 15; color: Qt.tint("#f5142331", Qt.alpha(form.tint, 0.2)) }
            contentItem: ListView {
                id: sessionList
                clip: true
                model: sessions.delegateModel
                currentIndex: sessions.highlightedIndex
                highlightMoveDuration: 0
                boundsBehavior: Flickable.StopAtBounds
                Basic.ScrollIndicator.vertical: Basic.ScrollIndicator {}
            }
        }
    }
    component PowerSymbol: Shape {
        id: symbol
        property color ink: "white"
        property bool restart: false
        width: 24
        height: 24
        ShapePath {
            strokeColor: symbol.ink
            strokeWidth: 1.8
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            fillColor: "transparent"
            PathSvg {
                path: symbol.restart
                    ? "M4 10 A8.3 8.3 0 1 1 5 17 M4 4 V10 H10"
                    : "M12 3 V12 M7 5.8 A8.4 8.4 0 1 0 17 5.8"
            }
        }
    }
    component PowerChoice: Basic.MenuItem {
        id: choice
        required property bool restart
        implicitHeight: Math.max(40, Math.round(48 * form.unit))
        leftPadding: 42
        rightPadding: 14
        hoverEnabled: true
        opacity: enabled ? 1 : 0.45
        background: Rectangle {
            radius: 11
            color: choice.down ? Qt.tint("#172232", Qt.alpha(form.accent, 0.40))
                : choice.highlighted || choice.hovered ? Qt.tint("#172232", Qt.alpha(form.accent, 0.23)) : "transparent"
            border.width: choice.visualFocus ? 1 : 0
            border.color: form.accent
        }
        PowerSymbol {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            scale: 0.83
            restart: choice.restart
            ink: choice.highlighted || choice.hovered ? "white" : restart ? form.accent : "#ffb6aa"
        }
        contentItem: Text {
            text: choice.text
            font.family: form.uiFamily
            font.pixelSize: sessions.font.pixelSize
            color: "white"
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
    Basic.Button {
        id: powerButton
        objectName: "powerButton"
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: Math.max(80, 92 * form.unit)
        anchors.bottomMargin: sessions.anchors.bottomMargin
        width: sessions.height
        height: width
        visible: sddm.canPowerOff || sddm.canReboot
        enabled: !form.busy
        hoverEnabled: true
        Accessible.name: Tr.t("controlCenter.power")
        focusPolicy: Qt.StrongFocus
        background: Rectangle {
            radius: height / 2
            color: power.visible || powerButton.hovered ? "#dd233646" : "#b3142331"
            border.width: powerButton.visualFocus ? 1 : 0
            border.color: form.accent
        }
        contentItem: Item {
            PowerSymbol {
                anchors.centerIn: parent
                scale: 0.85
                ink: power.visible ? form.accent : "white"
            }
        }
        onClicked: power.open()
        Keys.onReturnPressed: power.open()
        Keys.onEnterPressed: power.open()
        Basic.Menu {
            id: power
            objectName: "powerMenu"
            x: powerButton.width - width
            y: -height - 6
            width: Math.max(204, sessions.width)
            padding: 5
            spacing: 2
            focus: true
            onOpened: {
                currentIndex = restartItem.enabled ? 0 : 1;
                itemAt(currentIndex).forceActiveFocus(Qt.TabFocusReason);
            }
            onClosed: form.forceActiveFocus()
            background: Rectangle {
                radius: 16
                color: Qt.tint("#f5142331", Qt.alpha(form.tint, 0.2))
            }
            PowerChoice {
                id: restartItem
                restart: true
                text: Tr.t("common.restart")
                enabled: sddm.canReboot
                onTriggered: sddm.reboot()
            }
            PowerChoice {
                restart: false
                text: Tr.t("common.poweroff")
                enabled: sddm.canPowerOff
                onTriggered: sddm.powerOff()
            }
        }
    }
}
