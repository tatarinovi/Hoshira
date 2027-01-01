pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import QtQuick.Layouts
import "../design"
import "../services"
import "../layout"

Item {
    id: preview
    required property CoreLink link
    readonly property string output: Quickshell.screens.find(s => s.name === link.preferences.primary_output)?.name || link.desktop?.workspaces?.find(w => w.focused)?.output || Screen.name
    readonly property string path: link.wallpapers[output] ?? link.wallpapers["*"] ?? ""
    readonly property alias wallpaperUrl: picture.source
    readonly property int corner: Tokens.corner(16)
    Layout.fillWidth: true
    implicitHeight: Math.max(136, Math.min(192, Math.round(width / 16) * 4))
    clip: true
    Image {
        id: picture
        objectName: "styleWallpaper"
        anchors.fill: parent
        asynchronous: true
        retainWhileLoading: true
        sourceSize: Qt.size(1440, 720)
        readonly property url builtin: Qt.resolvedUrl("../assets/dusk.png")
        property string failedPath: ""
        source: preview.path && failedPath !== preview.path
            ? "file://" + preview.path.split("/").map(encodeURIComponent).join("/") : builtin
        onStatusChanged: if (status === Image.Error && source !== builtin) failedPath = preview.path
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -preview.corner
        color: "transparent"
        radius: preview.corner * 2
        border.width: preview.corner
        border.color: Tokens.panel
    }
    component Capsule: Glass {
        id: capsule
        default property alias contents: items.data
        implicitWidth: items.implicitWidth + 24
        implicitHeight: 34 + Tokens.delta
        radius: Tokens.corner(height / 2)
        joinedEdge: Tokens.edgeAttached ? 1 : 0
        tint: Qt.alpha(Tokens.tint, preview.link.surfaceOpacity / 100)
        wallpaper: picture
        EdgeJoin { atTop: capsule.joinedEdge !== -1; ink: capsule.tint }
        RowLayout {
            id: items
            anchors.centerIn: parent
            spacing: 12
        }
    }
    component Label: PageText {
        font.pixelSize: Tokens.label
        font.family: Tokens.numberFont
        font.weight: Font.Medium
        color: Tokens.text
        style: Text.Outline
        styleColor: Tokens.panel
    }
    Capsule {
        anchors {left: parent.left; top: parent.top; margins: Tokens.edgeAttached ? 0 : 12}
        Rectangle {
            implicitHeight: 24
            implicitWidth: 30
            radius: Tokens.radius
            color: Tokens.panelSelection
            Label {anchors.centerIn: parent; text: "1"; color: Tokens.fgAccent}
        }
        Label {text: "2"}
        Label {text: "3"}
    }
    Capsule {
        anchors {horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Tokens.edgeAttached ? 0 : 12}
        Label {text: "18:42"}
        SettingsFox {}
        Label {visible: preview.width > 525; text: Tr.t("stylePreview.dateSample"); font.family: Tokens.uiFont}
    }
    Capsule {
        anchors {right: parent.right; top: parent.top; margins: Tokens.edgeAttached ? 0 : 12}
        Label {visible: preview.width > 525; text: Tr.t("display.exampleLayout")}
        Glyph {kind: "wifi"; size: 16}
        Glyph {kind: "sound"; size: 16}
        Glyph {kind: "bell"; size: 16}
    }
    Capsule {
        anchors {left: parent.left; bottom: parent.bottom; margins: Tokens.edgeAttached ? 0 : 16}
        joinedEdge: Tokens.edgeAttached ? -1 : 0
        radius: Tokens.radius
        implicitHeight: 44
        Glyph {kind: "sound"}
        Rectangle {
            implicitWidth: 124
            implicitHeight: Tokens.expressive ? 10 : 4
            radius: 2
            color: Tokens.track
            Rectangle {
                height: parent.height
                width: parent.width * 0.67
                radius: 2
                color: Tokens.accent
                Rectangle {
                    anchors {verticalCenter: parent.verticalCenter; horizontalCenter: parent.right}
                    width: Tokens.expressive ? 5 : 13; height: Tokens.expressive ? 20 : width; radius: width / 2
                    color: Tokens.accent
                }
            }
        }
        Label {text: "67 %"}
    }
}
