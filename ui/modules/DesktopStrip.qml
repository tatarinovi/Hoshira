pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import "../services"
import "../design"
import "TaskNames.js" as TaskNames

Flickable {
    id: strip
    required property LauncherService launcher
    required property string kind
    required property var entries
    signal activate(string targetId)
    readonly property bool workspace: kind === "workspace"

    implicitWidth: row.implicitWidth
    contentWidth: row.implicitWidth
    contentHeight: height
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.HorizontalFlick
    clip: true
    WheelHandler {
        target: null
        onWheel: event => {
            const delta = event.angleDelta.y || event.angleDelta.x;
            strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, strip.contentX - delta / 2));
        }
    }
    Row {
        id: row
        height: strip.height
        spacing: Tokens.gap / 2
        Repeater {
            model: strip.entries
            delegate: T.AbstractButton {
                id: entry
                required property var modelData
                readonly property bool selected: strip.workspace ? modelData.active : modelData.focused
                readonly property string appId: modelData.app_id ?? ""
                readonly property var app: strip.workspace ? null : strip.launcher.application(appId)
                readonly property string title: modelData.title || text
                readonly property color ink: Tokens.expressive && selected ? Tokens.primaryContainerInk : selected || hovered ? Tokens.text : Tokens.muted
                text: strip.workspace ? (modelData.name || String(modelData.index)) : TaskNames.label(appId, modelData.title, app?.name, modelData.id)
                Accessible.name: title
                Hint { showing: entry.hovered && !entry.pressed && (entry.title !== entry.text || label.truncated); text: entry.title }
                height: Tokens.itemHeight
                anchors.verticalCenter: parent.verticalCenter
                readonly property int iconInset: strip.workspace ? 0 : taskIcon.implicitWidth + Tokens.gap
                width: Math.min(Tokens.taskWidth, Math.max(Tokens.itemHeight, label.implicitWidth + iconInset + Tokens.gap * 3))
                hoverEnabled: true
                onClicked: strip.activate(modelData.id)
                HoverHandler { enabled: Tokens.expressive && entry.enabled; cursorShape: Qt.PointingHandCursor }
                background: PanelState {
                    control: entry
                    active: entry.selected
                    classicRadius: Tokens.corner(height / 2)
                    classicColor: entry.selected ? Tokens.panelSelection : entry.hovered ? Tokens.hover : "transparent"
                }
                contentItem: Item {
                    TaskGlyph {
                        id: taskIcon
                        visible: !strip.workspace
                        anchors.left: parent.left
                        anchors.leftMargin: Tokens.gap * 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        appId: entry.appId
                        categories: entry.app?.categories ?? []
                        ink: entry.ink
                    }
                    Text {
                        id: label
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.gap + entry.iconInset
                        anchors.rightMargin: Tokens.gap
                        text: entry.text
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.family: strip.workspace && !entry.modelData.name ? Tokens.numberFont : Tokens.uiFont
                        font.pixelSize: Tokens.body
                        font.weight: entry.selected ? Font.DemiBold : Font.Normal
                        color: entry.ink
                    }
                }
            }
        }
    }
}
