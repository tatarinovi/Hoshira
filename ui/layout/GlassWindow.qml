pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"

// A layer's namespace is fixed at map time. Quickshell retains the old
// background-effect object until its QWindow is destroyed. Mapping earlier
// leaves the replacement wl_surface without a clip and shades the entire layer.
PanelWindow { // qmllint disable uncreatable-type
    id: layerWindow
    required property string normalNamespace
    property string liquidNamespace: "hoshira-liquid-panel"
    required property Region liquidRegion
    property Region normalRegion: null
    property bool requestedVisible: false
    property QtObject retiringWindow: null
    property bool lensEnabled: true
    readonly property bool nativeLens: Tokens.liquidGlass && lensEnabled
    property string mappedNamespace: nativeLens ? liquidNamespace : normalNamespace
    onNativeLensChanged: {
        if (visible) retiringWindow = contentItem.Window.window;
        mappedNamespace = nativeLens ? liquidNamespace : normalNamespace;
    }
    visible: requestedVisible && !retiringWindow
    WlrLayershell.namespace: mappedNamespace
    BackgroundEffect.blurRegion: !visible || Tokens.expressive ? null : nativeLens ? liquidRegion : normalRegion
}
