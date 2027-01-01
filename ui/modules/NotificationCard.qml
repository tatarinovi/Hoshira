pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import QtQuick.Effects
import "../design"

Rectangle {
    id: card
    required property var notices
    required property bool folded
    required property bool closeLeft
    property int depth: 0
    property var entry: null
    property bool present: false
    property real shift: 0
    readonly property bool dragging: swipe.active
    readonly property var live: entry ? notices.live[entry.key] : null
    readonly property var actions: (live?.notice?.actions ?? []).filter(a => a.identifier !== "default")
    readonly property var primary: live?.notice?.actions?.find(a => a.identifier === "default")
    readonly property int natural: Math.ceil(Math.max(84 + 3 * Tokens.delta, copy.implicitHeight + 24))
        + (actions.length ? 39 + Tokens.delta : 0)
    color: Tokens.liquidGlass ? "transparent" : Tokens.expressive ? (folded ? Tokens.surface : Tokens.surfaceHigh) : Qt.alpha(Tokens.tint, folded ? 0.8 : 0.47 + Tokens.glass.a * 0.53)
    border.color: Tokens.expressive ? Tokens.outlineVariant : Qt.alpha(Tokens.text, 0.10)
    border.width: Tokens.expressive || Tokens.liquidGlass ? 0 : 1
    x: (parent.width - width) / 2 + shift
    property real visibilityFactor: present ? (folded && !Tokens.expressive ? 0.84 - 0.14 * depth : 1) : 0
    readonly property real travel: Math.min(1, Math.abs(shift) / Math.max(1, width))
    opacity: visibilityFactor * (1 - travel * travel)
    // Compositor blur is binary. Release it while the glass still covers the background.
    readonly property bool blurVisible: present && !glide.running && opacity >= 0.80
    visible: opacity > 0
    enabled: present && !folded && !glide.running
    Behavior on visibilityFactor { enabled: card.present || card.travel < 1; NumberAnimation { duration: Tokens.bannerFade } }
    NumberAnimation {
        id: springBack
        target: card
        property: "shift"
        to: 0
        duration: Tokens.bannerShift
        easing.type: Easing.OutCubic
    }
    function showEntry(value: var, index: int): void {
        if (entry?.key !== value.key) {
            springBack.stop();
            glide.stop();
            shift = 0;
        }
        entry = value;
        depth = index;
        present = true;
    }
    function close(direction: int): void {
        if (!present) return;
        if (glide.running) return;
        springBack.stop();
        glide.to = direction * width;
        glide.start();
    }
    NumberAnimation {
        id: glide
        target: card
        property: "shift"
        duration: Tokens.bannerSwipe
        easing.type: Easing.OutQuad
        onFinished: if (card.present) card.notices.dismiss(card.entry.key)
    }
    onPresentChanged: if (!present && opacity <= 0) entry = null
    onOpacityChanged: if (!present && opacity <= 0) entry = null

    component Label: Text {
        textFormat: Text.PlainText
        color: Tokens.text
        elide: Text.ElideRight
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        Layout.fillWidth: true
    }
    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 12
        anchors.leftMargin: 16
        spacing: 5
        visible: opacity > 0
        opacity: card.folded ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Tokens.bannerFade } }
        Item {
            id: header
            clip: true
            Layout.fillWidth: true
            Layout.fillHeight: true
            DragHandler {
                id: swipe
                target: null
                yAxis.enabled: false
                onActiveTranslationChanged: if (active) card.shift = Math.max(-0.96 * card.width, Math.min(0.96 * card.width, activeTranslation.x))
                onActiveChanged: if (active) springBack.stop(); else {
                    if (Math.abs(card.shift) >= card.width * 0.28)
                        card.close(card.shift < 0 ? -1 : 1);
                    else springBack.restart();
                }
            }
            RowLayout {
                anchors.fill: parent
                spacing: 11
                Item {
                    id: artwork
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 44
                    function resolveIcon(name: string): string {
                        if (!name) return "";
                        if (name.startsWith("/")) return "file://" + name;
                        if (name.startsWith("image://icon/")) name = name.slice(13);
                        if (name.startsWith("file://") || name.startsWith("image://")) return name;
                        return Quickshell.iconPath(name, true);
                    }
                    readonly property string fallback: {
                        const id = card.entry?.desktopEntry || card.entry?.app;
                        if (!id || !DesktopEntries.applications.values.length) return "";
                        return resolveIcon(DesktopEntries.heuristicLookup(id)?.icon ?? "");
                    }
                    readonly property string icon: resolveIcon(card.entry?.icon ?? "") || fallback
                    Rectangle {
                        id: avatarMask
                        anchors.fill: parent
                        radius: width / 2
                        visible: avatar.status !== Image.Ready && appIcon.status !== Image.Ready
                        color: visible ? Tokens.surface : "white"
                        layer.enabled: avatar.layer.enabled
                        Glyph {
                            anchors.centerIn: parent
                            visible: avatarMask.visible
                            kind: "bell"
                            ink: Tokens.accent
                        }
                    }
                    Image {
                        id: avatar
                        anchors.fill: parent
                        readonly property string requested: card.present ? card.entry?.image ?? "" : ""
                        source: artwork.resolveIcon(requested)
                        sourceSize: Qt.size(88, 88)
                        fillMode: Image.PreserveAspectCrop
                        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software && status === Image.Ready
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: avatarMask; autoPaddingEnabled: false }
                    }
                    Image {
                        id: appIcon
                        objectName: "notificationAppIcon"
                        source: parent.icon
                        sourceSize: Qt.size(64, 64)
                        width: avatar.status === Image.Ready ? 18 : 30
                        height: width
                        x: avatar.status === Image.Ready ? 28 : 7
                        y: x
                        fillMode: Image.PreserveAspectFit
                    }
                }
                ColumnLayout {
                    id: copy
                    Layout.minimumWidth: 0
                    Layout.fillWidth: true
                    spacing: 0
                    Label {
                        text: card.entry?.app ?? ""
                        visible: text !== title.text
                        color: Tokens.accent
                        font.pixelSize: Tokens.caption
                    }
                    Label {
                        id: title
                        text: card.entry?.summary ?? ""
                        font.family: Tokens.headingFont
                        font.pixelSize: Tokens.subtitle
                        font.weight: Font.DemiBold
                    }
                    Label {
                        visible: !!text
                        objectName: "bannerBody"
                        text: (card.entry?.body ?? "").trim()
                        Layout.minimumWidth: 0
                        wrapMode: Text.Wrap
                        maximumLineCount: 5
                        color: Tokens.muted
                    }
                }
                PanelIcon {
                    id: closeButton
                    Layout.alignment: Qt.AlignTop
                    implicitWidth: 27
                    implicitHeight: 27
                    glyph: "close"
                    text: Tr.t("notificationCard.closeNotification")
                    onClicked: card.close(card.closeLeft ? -1 : 1)
                }
            }
            TapHandler {
                enabled: !!card.primary
                margin: 0
                onTapped: point => {
                    if (point.position.x < header.width - closeButton.width)
                        card.notices.invoke(card.entry.key, card.primary);
                }
            }
        }
        ListView {
            id: buttons
            visible: count > 0
            Layout.fillWidth: true
            Layout.preferredHeight: 32 + Tokens.delta
            Layout.rightMargin: 4
            model: card.actions
            spacing: 8
            orientation: ListView.Horizontal
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            delegate: ActionButton {
                id: choice
                required property var modelData
                required property int index
                text: modelData.text || Tr.t("common.open")
                width: buttons.count === 1 ? Math.min(buttons.width, Math.max(108, implicitWidth))
                    : Math.floor((buttons.width - buttons.spacing) / (buttons.count === 2 ? 2 : 2.3))
                height: buttons.height
                onClicked: card.notices.invoke(card.entry.key,modelData)
                background: Rectangle {
                    color: choice.index ? Tokens.hover : Tokens.accent
                    opacity: choice.down ? 0.72 : choice.hovered ? 0.88 : 1
                    radius: Tokens.corner(height / 2)
                }
                contentItem: Label {
                    text: choice.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.weight: Font.DemiBold
                    color: choice.index ? Tokens.accent : Tokens.accentInk
                }
                Hint { showing: choice.hovered && choice.implicitWidth > choice.width; text: choice.text }
            }
            WheelHandler {
                target: null
                onWheel: event => buttons.contentX = Math.max(0, Math.min(buttons.contentWidth - buttons.width,
                    buttons.contentX - event.angleDelta.y))
            }
        }
    }
    Rectangle {
        id: deadline
        objectName: "notificationDeadline"
        height: 2
        radius: 1
        anchors.bottom: parent.bottom
        x: card.radius
        visible: card.present && !card.folded && !Tokens.reducedMotion && !card.actions.length
        width: (card.width - 2 * card.radius) * fraction
        color: Tokens.accent
        property real fraction: 1
        readonly property var timer: card.entry?.reminderTimer ?? card.live?.display
        function refresh(): void {
            countdown.stop();
            if (!timer?.running) return;
            const duration = Math.max(0, timer.deadline - Date.now());
            fraction = Math.min(1, duration / ((card.notices.link.preferences.banner_seconds ?? 5) * 1000));
            countdown.duration = duration;
            if (visible) countdown.start();
        }
        onVisibleChanged: refresh()
        onTimerChanged: refresh()
        Connections {
            target: deadline.timer ?? null
            function onRunningChanged() { deadline.refresh(); }
        }
        NumberAnimation { id: countdown; target: deadline; property: "fraction"; to: 0 }
    }
}
