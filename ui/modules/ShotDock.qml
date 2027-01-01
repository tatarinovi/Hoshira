pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "island"
import "../design"
import "../i18n/Tr.js" as Tr

Item {
    id: dock
    property bool multiple: false
    property string output: ""
    signal full()
    signal allScreens()
    signal pick()
    signal dismiss()

    implicitWidth: actions.implicitWidth + 12
    implicitHeight: actions.implicitHeight + 12
    property string wallpaperPath: ""
    property rect viewport: Qt.rect(0, 0, parent?.width ?? 0, parent?.height ?? 0)
    required property Image frame
    readonly property real radius: Math.min(height / 2, Tokens.corner(18))

    // The frozen desktop is already inside this surface, above compositor
    // blur. Filter only an overscanned patch, then mask the glass once.
    CardBackdrop {
        id: pane
        anchors.fill: parent
        radius: dock.radius
        fill: software ? Qt.tint(Tokens.panel, Tokens.glass) : Tokens.panel
        Loader {
            anchors.fill: parent
            active: !Tokens.expressive && !pane.software && dock.visible && dock.frame.status === Image.Ready
            sourceComponent: Item {
                ShaderEffectSource {
                    id: patch
                    readonly property int pad: 36
                    sourceItem: dock.frame
                    sourceRect: Qt.rect(dock.x-pad, dock.y-pad, dock.width+2*pad, dock.height+2*pad)
                    width: sourceRect.width
                    height: sourceRect.height
                    x: -pad
                    y: -pad
                    textureSize: Qt.size(Math.ceil(width/3), Math.ceil(height/3))
                    smooth: true
                    visible: false
                    live: false
                    onSourceRectChanged: scheduleUpdate()
                }
                MultiEffect {
                    anchors.fill: patch
                    source: patch
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 32
                    blur: 1
                }
                Rectangle {
                    anchors.fill: parent
                    color: Tokens.light ? Qt.alpha(Tokens.panel, 0.45) : Qt.alpha(Qt.darker(Tokens.panel, 1.65), 0.78)
                }
            }
        }
        GlassWallpaper {
            id: lensSource
            visible: false
            width: dock.viewport.width
            height: dock.viewport.height
            enabledSource: dock.visible && Tokens.glassMaterial === "lens"
            path: dock.wallpaperPath
        }
        Glass {
            anchors.fill: parent
            visible: !pane.software
            wallpaper: lensSource
            offset: Qt.point(dock.x - dock.viewport.x, dock.y - dock.viewport.y)
            radius: 0
            corner: dock.radius
            masked: true
        }
    }

    // Leave the seams between buttons out of the selection underneath.
    MouseArea { anchors.fill: parent; hoverEnabled: true }
    HoverHandler { id: pointer }

    component Tool: ActionButton {
        id: tool
        required property string symbol
        readonly property bool highlighted: hovered || (visualFocus && !pointer.hovered)
        readonly property color ink: highlighted ? Tokens.accentInk : Tokens.text
        implicitWidth: 36
        implicitHeight: 36
        padding: 0
        leftPadding: 0
        rightPadding: 0
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) click(); }
        background: Rectangle {
            radius: Math.min(Tokens.radius, 11)
            color: tool.down ? Qt.tint(Tokens.accent, Qt.alpha(Tokens.accentInk, 0.15)) : Tokens.accent
            opacity: tool.highlighted ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
        }
        contentItem: Item {
            Row {
                anchors.centerIn: parent
                Repeater {
                    model: tool.symbol === "monitor" ? 2 : 1
                    Glyph {
                        kind: tool.symbol
                        ink: tool.ink
                        size: tool.symbol === "monitor" ? 15 : 19
                        stroke: tool.symbol === "monitor" ? 2.3 : 1.85
                        Behavior on ink { ColorAnimation { duration: Tokens.fade } }
                    }
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: tool.visualFocus && !tool.highlighted
            radius: Math.min(Tokens.radius, 11)
            color: "transparent"
            border.color: Tokens.focusRing
        }
        Hint { showing: tool.highlighted && !tool.down; text: tool.text }
    }

    Row {
        id: actions
        anchors.centerIn: parent
        spacing: 4
        Tool {
            objectName: "shotScreen"
            symbol: "shot_screen"
            text: Tr.t("common.wholeScreen") + (dock.multiple && dock.output ? " (" + dock.output + ")" : "") + " · F"
            onClicked: dock.full()
        }
        Tool {
            objectName: "shotAllScreens"
            visible: dock.multiple
            symbol: "monitor"
            text: Tr.t("common.allMonitors") + " · Shift+F"
            onClicked: dock.allScreens()
        }
        Tool {
            objectName: "shotDropper"
            symbol: "shot_dropper"
            text: Tr.t("common.eyedropper")
            onClicked: dock.pick()
        }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 20; color: Tokens.divider }
        Tool {
            objectName: "shotDismiss"
            symbol: "close"
            text: Tr.t("shotEditor.closeEsc")
            onClicked: dock.dismiss()
        }
    }
}
