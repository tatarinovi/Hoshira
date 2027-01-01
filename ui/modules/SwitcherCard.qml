pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import "../design"
import "TaskNames.js" as TaskNames

Item {
    id: card
    required property var entry
    required property string previewId
    required property bool selected
    required property bool privateMode
    required property string lib
    required property int distance
    required property bool inStrip
    signal choose()
    readonly property string appId: entry.app_id || ""
    readonly property var app: appId ? DesktopEntries.heuristicLookup(appId) : null
    readonly property string label: privateMode ? (app?.name || appId || Tr.t("common.window"))
        : TaskNames.label(appId, entry.title, app?.name, entry.id)
    readonly property int artHeight: height - 58
    readonly property string icon: app?.icon ? Quickshell.iconPath(app.icon, true) : ""

    Rectangle {
        anchors.fill: parent
        color: card.selected && Tokens.expressive ? Tokens.primaryContainer : card.selected ? Qt.alpha(Tokens.accent, 0.16) : hover.hovered ? Tokens.hover : "transparent"
        radius: Tokens.radius
        Behavior on color { ColorAnimation { duration: Tokens.fade } }
    }
    Rectangle {
        width: parent.width
        height: card.artHeight
        radius: Tokens.radius
        color: Tokens.surface
        border.width: card.selected ? 2 : 0
        border.color: Tokens.accent
        Image {
            id: preview
            anchors.fill: parent
            anchors.margins: Math.max(4, Tokens.radius / 3)
            cache: false
            fillMode: Image.PreserveAspectFit
            visible: !card.privateMode && status === Image.Ready
        }
        Loader {
            id: shot
            readonly property string targetId: card.inStrip && !card.privateMode ? card.previewId : ""
            onTargetIdChanged: {
                sourceComponent = null;
                preview.source = "";
                if (targetId) sourceComponent = grabber;
            }
        }
        Component {
            id: grabber
            Process {
                id: capture
                command: [card.lib + "/hoshira-preview", shot.targetId]
                readonly property Timer delay: Timer {
                    interval: 15 + card.distance * 65
                    running: true
                    onTriggered: capture.running = true
                }
                stdout: SplitParser {
                    onRead: line => {
                        if (!card.privateMode && line.startsWith("data:image/png;base64,"))
                            preview.source = line;
                    }
                }
            }
        }
        TaskGlyph {
            anchors.centerIn: parent
            visible: !preview.visible
            appId: card.appId
            categories: card.app?.categories ?? []
            ink: Tokens.muted
            size: 38
        }
    }
    Image {
        id: appIcon
        x: 10
        y: card.artHeight + 14
        width: 30
        height: 30
        source: card.icon
        visible: status === Image.Ready
    }
    TaskGlyph {
        x: 13
        y: card.artHeight + 17
        visible: !appIcon.visible
        appId: card.appId
        categories: card.app?.categories ?? []
        ink: Tokens.accent
        size: 24
    }
    Column {
        x: 50
        width: parent.width - 58
        y: card.artHeight + (58-height)/2
        spacing: 2
        Text {
            width: parent.width
            text: card.label
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.body
            font.weight: Font.DemiBold
            textFormat: Text.PlainText
            color: Tokens.text
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            visible: !card.privateMode && !!text && text !== card.label
            text: card.entry.title ?? ""
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.caption
            textFormat: Text.PlainText
            color: Tokens.muted
            elide: Text.ElideRight
        }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: card.choose() }
}
