pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"
import "../modules"
import "../modules/desktop"
import "../services"

// Wayland supplies the concrete PanelWindow type.
PanelWindow { // qmllint disable uncreatable-type
    id: desktop
    required property var display
    required property string wallpaper
    required property int blurRadius
    required property bool primary
    required property CoreLink link
    required property DesktopTools tools
    readonly property string outputName: display?.name ?? ""
    property alias board: cards
    property Item lensHost: null
    readonly property bool showBoard: !link.desktop?.overview && !(tools.editing && tools.output === outputName)
    property bool starting: false
    readonly property bool backdropReady: backdrop.front.status === Image.Ready
        && (backdrop.front.source === backdrop.requested || backdrop.failedSource === backdrop.requested)

    screen: display
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "hoshira-wallpaper"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    color: Tokens.panel

    Wallpaper {
        id: backdrop
        anchors.fill: parent
        path: desktop.wallpaper
        radius: desktop.blurRadius
        pauseMotion: desktop.starting || (desktop.link.gamePauseMotion && desktop.link.gameOn(desktop.outputName))
    }
    Loader {
        anchors.fill: parent
        readonly property string effect: desktop.tools.previewEffect
        id: atmosphere
        active: !!effect && desktop.visible && !desktop.link.desktop?.overview && !backdrop.reducedMotion
                && !desktop.link.desktop?.perches?.[desktop.outputName]?.fullscreen
        sourceComponent: WeatherVeil { kind: atmosphere.effect }
    }
    WallLayers {
        id: layers
        link: desktop.link
        path: desktop.wallpaper
    }
    OutputLight {
        link: desktop.link
        frame: backdrop.front
        outputName: desktop.outputName
        editing: desktop.tools.editing && desktop.tools.output === desktop.outputName
    }
    // Only the backdrop stays stationary during Niri workspace transitions.
    // The transparent bottom surface routes input to these same items.
    WidgetBoard {
        id: cards
        // Keep a single board, including the foreground cutout. Umbriel samples
        // the wallpaper below the board, before painting labels and artwork.
        parent: desktop.lensHost ?? desktop.contentItem
        wallAccent: backgroundPalette.colors.length ? Tokens.readableAccent(backgroundPalette.highlight) : Tokens.accent
        link: desktop.link
        status: desktop.tools.status
        foreground: !backdrop.transitioning && backdrop.front.source === backdrop.requested && !backdrop.amount ? layers.front : ""
        outputName: desktop.outputName
        luminanceGrid: desktop.link.luminanceMaps[desktop.outputName] ?? []
        visible: desktop.showBoard
        anchors.fill: parent
        anchors.margins: 16
        anchors.topMargin: 72
        anchors.bottomMargin: 72
        hideNotes: desktop.link.conceals("notes", desktop.outputName)
        items: desktop.link.preferences.widgets?.[desktop.outputName] ?? []
        weather: desktop.tools.weather
        onChooseCity: desktop.link.openSettingField(3, Tr.t("common.weather"), -1)
        clock: desktop.tools.timeSource
        media: desktop.tools.media
    }
    WallpaperPalette {
        id: backgroundPalette
        readonly property bool automatic: desktop.primary && (Tokens.prefs.auto_accent || Tokens.prefs.auto_tint
                || Tokens.prefs.naomi_3d?.accent === "wallpaper")
        source: automatic || cards.wantsWallAccent
            ? (backdrop.failedSource === backdrop.requested ? backdrop.builtin : backdrop.requested) : ""
    }
    Binding {
        target: Tokens
        property: "wallpaperAccent"
        when: backgroundPalette.automatic && backgroundPalette.colors.length > 0
        value: backgroundPalette.highlight
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: Tokens
        property: "wallpaperSecondary"
        when: backgroundPalette.automatic && backgroundPalette.colors.length > 0
        value: backgroundPalette.secondary
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: Tokens
        property: "wallpaperTint"
        when: backgroundPalette.automatic && backgroundPalette.colors.length > 0
        value: backgroundPalette.shade
        restoreMode: Binding.RestoreNone
    }
}
