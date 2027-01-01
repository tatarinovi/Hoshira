pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import QtQuick.Layouts
import "../design"
import "../services"

Item {
    id: preview
    required property CoreLink link
    readonly property string output: Quickshell.screens.find(s => s.name === link.preferences.primary_output)?.name || link.desktop?.workspaces?.find(w => w.focused)?.output || Screen.name
    readonly property string path: link.wallpapers[output] ?? link.wallpapers["*"] ?? ""
    readonly property alias wallpaperUrl: picture.source
    readonly property bool line: link.panelMode === "line"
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
        tint: Tokens.expressive ? Tokens.surface : Qt.alpha(Tokens.tint, preview.link.surfaceOpacity / 100)
        wallpaper: picture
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
    // Illustrate the five Line zones without starting any live services.
    Loader {
        objectName: "styleLinePreview"
        active: preview.line
        width: parent.width
        height: Tokens.lineHeight
        sourceComponent: Glass {
            id: strip
            radius: 0
            border.width: 0
            wallpaper: picture
            tint: Tokens.expressive ? Tokens.surface : Qt.alpha(Tokens.tint, preview.link.surfaceOpacity / 100)
            readonly property bool wide: width > 620 + 14 * Tokens.delta
            RowLayout {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                HoshiraMark { Layout.preferredWidth: 23; Layout.preferredHeight: 19; background: Tokens.panel }
                Rectangle {
                    implicitWidth: 23; implicitHeight: 23
                    radius: Tokens.corner(12)
                    color: Tokens.panelSelection
                    Label { anchors.centerIn: parent; text: "1"; color: Tokens.fgAccent }
                }
                Label { visible: strip.wide; text: "2" }
                Label { visible: strip.wide; text: "3" }
            }
            RowLayout {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -Math.round(strip.width / 4)
                spacing: 5
                visible: strip.width > 360
                Glyph { kind: "brightness"; size: 16; ink: Tokens.accent }
                Label { visible: strip.width > 450; text: "18°" }
            }
            Label {
                anchors.centerIn: parent
                text: strip.width > 525 ? "18:42  ·  " + Tr.t("stylePreview.dateSample") : "18:42"
                font.family: Tokens.uiFont
            }
            RowLayout {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: Math.round(strip.width / 4)
                spacing: 7
                visible: strip.width > 360
                Glyph { kind: "music"; size: 16; ink: Tokens.accent }
                Label { visible: strip.wide; text: Tr.t("common.music"); font.family: Tokens.uiFont }
                Glyph { visible: strip.width > 525; kind: "play"; size: 14 }
            }
            RowLayout {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 9
                Label { visible: strip.wide; text: Tr.t("display.exampleLayout") }
                Glyph { visible: strip.width > 450; kind: "wifi"; size: 16 }
                Glyph { kind: "sound"; size: 16 }
                Glyph { kind: "bell"; size: 16 }
            }
        }
    }
    Capsule {
        visible: !preview.line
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
        visible: !preview.line
        anchors {horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Tokens.edgeAttached ? 0 : 12}
        objectName: "styleIslandPreview"
        Label {text: "18:42"}
        SettingsFox {}
        Label {visible: preview.width > 525; text: Tr.t("stylePreview.dateSample"); font.family: Tokens.uiFont}
    }
    Capsule {
        visible: !preview.line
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
