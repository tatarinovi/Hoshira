pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import "Board.js" as Board
import QtQuick.Layouts
import "../../design"
import "../../services"
import "../island/CalendarDays.js" as CalendarDays

Rectangle {
    id: face
    property bool hideNotes: false
    property bool editing: false
    property bool sceneHovered: false
    signal chooseCity()
    property var link: null
    property var status: null
    readonly property bool monitoring: kind === "network" || kind === "graph"
    readonly property bool suspended: !editing && (monitoring || kind === "scene" || kind === "phone" || kind === "bluetooth")
        && !!link?.desktop?.perches?.[outputName]?.fullscreen
    readonly property bool customFace: monitoring || kind === "scene" || kind === "phone" || kind === "bluetooth" || (kind === "music" && !!spec.cover) || (!!spec.face && !cityMissing)
    readonly property bool cityMissing: kind === "weather" && !weather.city
    required property var spec
    required property var clock
    required property var weather
    required property var media
    property string outputName: ""
    readonly property bool paused: (kind === "visualizer" || kind === "scene" || kind === "music") && !!media?.pauseVisualizers
        && (!media.coreLink?.gameLocal || media.coreLink.gameOn(outputName))
    readonly property string kind: spec.kind
    readonly property real labelScale:Math.max(0.82,Math.min(2.6,height/136,Math.sqrt(Math.max(0,width*height)/(260*158))))
    readonly property bool shown: visible && !!Window.window?.visible
    readonly property var player: shown && !suspended && (kind === "music" || kind === "scene") ? media?.player ?? null : null
    readonly property var locale: Qt.locale(Tr.localeName)
    // Plate roles adapted from Trendorin/yami v4.0.1 shell/src/widgets.rs panel and plate_notch.
    // MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
    property color wallAccent: Tokens.wallpaperAccent
    property color coverSecondary: Tokens.secondaryAccent
    property color coverAccent: Tokens.accent
    readonly property color widgetAccent: spec.widget_color === "wall" ? wallAccent
        : spec.widget_color === "cover" ? coverAccent : spec.widget_color || Tokens.accent
    readonly property bool plateEnabled: !(paused && kind === "visualizer")
        && !(Tokens.expressive && spec.material_background === false)
    readonly property bool liquidPlate: Tokens.liquidGlass && plateEnabled && Board.liquidPlate(spec)
    radius: spec.plate_shape === "round" ? Math.min(36, Tokens.corner(32))
        : spec.plate_shape === "square" || spec.plate_shape === "line" ? Tokens.corner(5)
        : Math.min(24,Tokens.corner(18))
    property real wallpaperLuma: -1
    readonly property bool adaptive: !Tokens.expressive && kind === "clock" && !!spec.local_contrast && wallpaperLuma >= 0
    // Keep the user's alpha. A matching light/dark backing reinforces the
    // contrast of the underlying image without changing the shell palette.
    readonly property color backing: !adaptive ? Tokens.tint
        : Qt.tint(Tokens.tint, wallpaperLuma >= 0.47 ? Qt.rgba(1,1,1,0.86) : Qt.rgba(0,0,0,0.86))
    readonly property real effectiveLuma: wallpaperLuma * (1 - color.a)
        + (0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b) * color.a
    readonly property color clockInk: effectiveLuma >= 0.47 ? "#0d1117" : "#ffffff"
    readonly property color mainInk: kind === "clock" && !!spec.widget_color ? widgetAccent : Tokens.text
    // Preserve the opacity of existing visualizers until explicitly toggled.
    color: {
        if (!plateEnabled || spec.plate_tone === "clear") return "transparent";
        if (spec.plate_tone === "solid") return Tokens.panel;
        if (Tokens.liquidGlass)
            return liquidPlate && spec.plate_tone === "tint" ? Qt.alpha(widgetAccent, 0.12) : "transparent";
        if (spec.plate_tone === "tint") return Qt.alpha(Qt.tint(Tokens.panel, Qt.alpha(widgetAccent, 0.16)), 0.88);
        if (spec.plate_tone === "glass" || !Tokens.expressive) return Qt.alpha(backing, spec.opacity/100);
        if (kind === "visualizer" && spec.material_background === undefined)
            return Qt.alpha(backing, spec.opacity/100);
        return Tokens.surface;
    }
    clip:kind!=="visualizer"
    // Board order uses integer depths, so a sibling can extend outside the
    // clipped content while still staying below the card and its edit handles.
    Loader {
        parent: face.parent
        visible: active
        active: face.shown && face.plateEnabled && (face.spec.plate_shadow === "hard" || face.spec.plate_shadow === "soft")
        z: face.z - 0.25
        x: face.x
        y: face.y
        width: face.width
        height: face.height
        sourceComponent: WidgetPlateShadow {
            objectName: "widgetShadow"
            corner: face.radius
            soft: face.spec.plate_shadow === "soft"
        }
    }
    Loader {
        anchors.fill: parent
        active: face.plateEnabled && ((!face.liquidPlate && !!face.spec.plate_tone) || face.spec.plate_shape === "line")
        sourceComponent: Rectangle {
            objectName: "widgetOutline"
            radius: face.radius
            color: "transparent"
            border.color: face.spec.plate_tone === "tint" ? Qt.alpha(face.widgetAccent, 0.65) : Tokens.divider
            Rectangle {
                visible: face.spec.plate_shape === "line"
                x: 2
                y: 4
                width: 3
                height: Math.max(0, parent.height - 8)
                radius: 1.5
                color: face.widgetAccent
            }
        }
    }
    readonly property int alignment: spec.content_align === "left" ? Text.AlignLeft
        : spec.content_align === "right" ? Text.AlignRight : Text.AlignHCenter
    component Line: Text {
        color: face.adaptive ? face.clockInk : face.mainInk
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        textFormat: Text.PlainText
        elide: Text.ElideRight
        horizontalAlignment: face.alignment
        Layout.fillWidth:true
    }
    Loader {
        active: face.shown && !face.suspended && face.monitoring && !!face.link
        sourceComponent: PerformanceClient { link: face.link }
    }
    Loader {
        anchors.fill: parent
        active: face.kind === "visualizer" && !face.paused && face.shown
        sourceComponent: AudioVisualizer {
            objectName: "audioVisualizer"
            accent: face.widgetAccent
            albumAccent: face.coverAccent
            albumSecondary: face.coverSecondary
            spec: face.spec
            coverUrl: face.spec.visualizer_style === "ring" ? face.media?.player?.trackArtUrl || "" : ""
            fullscreen: !!face.media?.coreLink?.ready
                && !!face.media.coreLink.desktop?.perches?.[face.outputName]?.fullscreen
        }
    }
    Loader {
        anchors.fill: parent
        anchors.margins: face.height < 180 ? 6 : 12
        active: face.shown && !face.suspended && face.customFace
        sourceComponent: {
            switch (face.kind) {
            case "graph": return graph;
            case "network": return network;
            case "bluetooth": return bluetooth;
            case "phone": return face.link ? phone : null;
            case "weather": return forecast;
            case "music": return face.spec.face === "vinyl" ? vinyl : playerCard;
            case "scene": return scene;
            case "calendar": return month;
            case "clock": return dial;
            default: return null;
            }
        }
        Component {
            id: graph
            WidgetGraph { spec: face.spec; accent: face.widgetAccent; samples: face.link?.samples ?? []; metric: face.spec.face ?? "cpu" }
        }
        Component {
            id: network
            WidgetNetwork { spec: face.spec; accent: face.widgetAccent; samples: face.link?.samples ?? [] }
        }
        Component {
            id: bluetooth
            WidgetBluetooth { accent: face.widgetAccent; status: face.status }
        }
        Component {
            id: phone
            WidgetPhone { accent: face.widgetAccent; link: face.link; output: face.outputName }
        }
        Component {
            id: scene
            MusicScene {
                objectName: "desktopMusicScene"
                accent: face.widgetAccent
                albumAccent: face.coverAccent
                albumSecondary: face.coverSecondary
                spec: face.spec
                player: face.player
                playing: !!face.media?.playing
                pauseVisualizer: face.paused
                desktopHover: face.sceneHovered
                lyric: face.media?.currentLine ?? ""
                nextLyric: face.media?.timedLines?.[face.media.lineIndex + 1]?.text ?? ""
                progress: player?.positionSupported && player.length > 0
                    ? Math.min(1, Math.max(0, player.position / player.length)) : 0
                readonly property var source: spec.face === "city" ? null : face.media
                property var subscribed: null
                function subscribe(service: var): void {
                    if (service === subscribed) return;
                    if (subscribed) subscribed.sceneViewers--;
                    subscribed = service?.sceneViewers !== undefined ? service : null;
                    if (subscribed) subscribed.sceneViewers++;
                }
                onSourceChanged: subscribe(source)
                Component.onCompleted: subscribe(source)
                Component.onDestruction: subscribe(null)
            }
        }
        Component {
            id: playerCard
            MusicPlayer {
                spec: face.spec
                player: face.player
                playing: !!face.media?.playing
                accent: face.widgetAccent
                pauseVisualizer: face.paused
                desktopHover: face.sceneHovered
                progress: player?.positionSupported && player.length > 0 ? player.position / player.length : 0
            }
        }
        Component {
            id: vinyl
            VinylPlayer { accent: face.widgetAccent; player: face.player; playing: !!face.media?.playing }
        }
        Component {
            id: forecast
            WidgetForecast { accent: face.widgetAccent; weather: face.weather }
        }
        Component {
            id: month
            WidgetMonth { accent: face.widgetAccent; now: face.clock.date; calendarLocale: face.locale }
        }
        Component {
            id: dial
            ClockDial {
                spec: face.spec
                clock: face.clock
                calendarLocale: face.locale
                ink: face.adaptive ? face.clockInk : face.mainInk
                accent: face.adaptive ? face.clockInk : face.widgetAccent
                muted: face.adaptive ? face.clockInk : Tokens.muted
                secondInk: face.adaptive ? face.clockInk : Tokens.warning
            }
        }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins:12
        spacing:4
        visible: !face.customFace && face.kind!=="note" && face.kind!=="visualizer"
        Item { Layout.fillHeight:true }
        Line {
            objectName:"widgetWeekday"
            visible:face.kind!=="clock" || (face.spec.show_weekday ?? true)
            color:face.adaptive ? face.clockInk : face.widgetAccent
            font.pixelSize:face.kind==="clock"?Math.round(Tokens.body*face.labelScale):Tokens.body
            fontSizeMode:Text.HorizontalFit
            minimumPixelSize:10
            font.weight: Font.DemiBold
            text: {
                if (!visible || !face.shown) return "";
                switch (face.kind) {
                case "clock": return face.locale.toString(face.clock.date,"dddd");
                case "calendar": return CalendarDays.monthName(face.locale, face.clock.date) + " " + face.clock.date.getFullYear();
                case "music": return face.player?.trackArtist || Tr.t("common.music");
                case "weather": return face.weather.place || Tr.t("common.weather");
                default: return "";
                }
            }
        }
        Line {
            objectName: "widgetMain"
            font.family: face.kind==="music" ? Tokens.headingFont : Tokens.numberFont
            font.weight:Font.Medium
            font.pixelSize: face.kind==="music" ? Tokens.title : Math.min(80,face.height*0.36)
            fontSizeMode:Text.HorizontalFit
            minimumPixelSize:14
            text: {
                if (!visible || !face.shown) return "";
                switch (face.kind) {
                case "clock": return face.clock.formatTime(face.spec.show_seconds ?? face.clock.showSeconds);
                case "calendar": return face.locale.toString(face.clock.date,"dd");
                case "weather": return face.weather.temperature===null ? "—" : Math.round(face.weather.temperature)+"°";
                case "music": return face.player?.trackTitle || Tr.t("common.noPlayback");
                default: return "";
                }
            }
        }
        Line {
            objectName:"widgetDate"
            visible:face.kind!=="music" && (!face.cityMissing || face.editing) && (face.kind!=="clock" || (face.spec.show_date ?? true))
            color:face.adaptive ? face.clockInk : Tokens.muted
            font.pixelSize:face.kind==="clock"?Math.round(Tokens.caption*face.labelScale):Tokens.caption
            fontSizeMode:Text.HorizontalFit
            minimumPixelSize:10
            text: !visible || !face.shown ? "" : face.kind==="weather" ? (face.weather.issue || face.weather.summary || (face.weather.loading ? Tr.t("common.updating") : Tr.t("widgetFace.specifyCitySettings"))) :
                face.kind==="calendar" ? face.locale.toString(face.clock.date,"dddd") : face.locale.toString(face.clock.date,"d MMMM")
        }
        Loader {
            Layout.alignment: Qt.AlignHCenter
            active: face.shown && face.cityMissing && !face.editing
            visible: active
            sourceComponent: ActionButton {
                objectName: "widgetChooseCity"
                text: Tr.t("common.chooseCity")
                onClicked: face.chooseCity()
            }
        }
        RowLayout {
            // Transport controls stay available on the desktop.
            visible:face.kind==="music" && !!face.player
            Layout.alignment:face.spec.content_align === "left" ? Qt.AlignLeft
                : face.spec.content_align === "right" ? Qt.AlignRight : Qt.AlignHCenter
            Repeater {
                model: face.player && face.kind === "music" && !face.customFace ? 3 : 0
                ActionButton {
                    required property int index
                    implicitWidth:38
                    leadingGlyph: index === 0 ? "previousTrack" : index === 2 ? "nextTrack" : face.media.playing ? "pause" : "play"
                    Accessible.name:[Tr.t("widgetFace.previous"),Tr.t("widgetFace.pausePlayback"),Tr.t("widgetFace.next")][index]
                    enabled:!!face.player && [face.player.canGoPrevious,face.player.canTogglePlaying,face.player.canGoNext][index]
                    onClicked: {
                        if(index===0) face.player.previous();
                        else if(index===1) face.player.togglePlaying();
                        else face.player.next();
                    }
                }
            }
        }
        Item {Layout.fillHeight:true}
    }
    Flickable {
        visible: face.kind==="note"
        anchors.fill:parent
        anchors.margins:16
        clip:true
        contentHeight:note.implicitHeight
        boundsBehavior:Flickable.StopAtBounds
        Text {
            id:note
            horizontalAlignment: face.spec.content_align ? face.alignment : Text.AlignLeft
            width:parent.width
            wrapMode:Text.Wrap
            textFormat:Text.PlainText
            color:face.spec.widget_color ? face.widgetAccent : Tokens.text
            text:face.hideNotes ? Tr.t("widgetFace.note") : face.spec.text || Tr.t("common.note")
            font.family:Tokens.uiFont
            font.pixelSize:Tokens.body+2
        }
    }
}
