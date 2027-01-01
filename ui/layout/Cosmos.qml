pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"

// One cold start per Quickshell process. Neither a new output nor a
// subscription reconnect should ever put a splash over a running session.
Scope {
    id: startup
    required property bool connected
    required property bool snapshot
    required property bool desktop
    required property bool blocked
    required property var surfaces
    property bool active: true
    readonly property bool configured: active && connected && snapshot && desktop
        && surfaces.length > 0 && surfaces.length === Quickshell.screens.length
    readonly property int prepared: configured ? surfaces.filter(o => o.backdropReady).length : 0
    readonly property real progress: !connected ? 0 : !snapshot ? .2 : !desktop ? .45 :
        !configured ? .6 : .7 + .3 * prepared / surfaces.length
    readonly property bool complete: configured && prepared === surfaces.length
    PersistentProperties {
        reloadableId: "hoshira-cosmos"
        onReloaded: startup.active = false
    }
    onBlockedChanged: if (blocked) active = false
    Component.onCompleted: if (blocked) active = false
    // Failure ceiling only. Never hold an otherwise usable desktop open.
    Timer { running: startup.active; interval: 10000; onTriggered: startup.active = false }
    // One normalized motion for every output. Retarget without restarting
    // the easing curve when several readiness signals arrive in one burst.
    property real displayed: active ? (complete ? 1 : progress) : 0
    Behavior on displayed {
        enabled: startup.active && !Tokens.reducedMotion
        SmoothedAnimation {
            velocity: 1.8
            maximumEasingTime: 120
            reversingMode: SmoothedAnimation.Immediate
        }
    }
    readonly property bool closing: active && complete && displayed >= 1
    property real fade: closing ? 0 : 1
    Behavior on fade {
        NumberAnimation { duration: Tokens.reducedMotion ? 0 : 180; easing.type: Easing.InQuad }
    }
    // A zero-duration fade can finish during evaluation of closing.
    // Release the panel surfaces after Qt has settled that binding.
    function finish(): void { if (closing && fade === 0) active = false; }
    onFadeChanged: if (fade === 0) Qt.callLater(finish)
    Variants {
        model: startup.active ? Quickshell.screens : []
        PanelWindow { // qmllint disable uncreatable-type
            id: window
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "hoshira-cosmos"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            color: "transparent"
            mask: Region {}
            Rectangle {
                anchors.fill: parent
                color: "#0a1128"
                opacity: startup.fade
                layer.enabled: startup.closing && !Tokens.reducedMotion
                // The approved sky includes the original cut-out Hoshira mark.
                Image {
                    id: sky
                    anchors.centerIn: parent
                    width: Math.min(parent.width * 2.6, Math.max(parent.width, parent.height * 16/9))
                    height: width * 9/16
                    source: "../assets/cosmos.webp"
                    cache: false
                    Rectangle {
                        id: rail
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: sky.height * 884/1440
                        width: sky.width * 720/2560
                        height: Math.max(2, sky.height * 10/1440)
                        radius: height/2
                        color: "#394962"
                        Rectangle {
                            id: fill
                            height: parent.height
                            width: parent.width * Math.min(1, startup.displayed)
                            radius: height/2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#9a96ff" }
                                GradientStop { position: .52; color: "#73c7ff" }
                                GradientStop { position: 1; color: "#86f3e5" }
                            }
                        }
                        Image {
                            x: fill.width - width/2
                            y: (rail.height - height)/2
                            width: rail.width * .5
                            height: width/3
                            source: "../assets/cosmos-star.svg"
                        }
                    }
                }
            }
        }
    }
}
