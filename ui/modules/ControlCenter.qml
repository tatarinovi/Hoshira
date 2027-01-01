pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "../services"
import "../settings/Navigation.js" as Nav

ColumnLayout {
    id: center
    required property StatusService service
    required property string outputName
    required property bool sessionActive
    required property real maximumHeight
    readonly property KeepAwake awake: service.awake
    property bool suspendRequested: false
    Connections {
        target: center.awake
        function onReleased(): void {
            if (center.suspendRequested && center.sessionActive) system.session("suspend");
            center.suspendRequested = false;
        }
    }
    readonly property WireGuard wg: service.wireguard
    readonly property Throne rawline: service.throne
    readonly property var audio: service.media
    readonly property var notices: service.notices
    readonly property var link: notices.link
    property int page: 0
    property bool discovery: false
    readonly property var network: service.rows.find(r => ["wifi", "wired"].includes(r.icon))
    readonly property var bluetooth: service.devices?.values.find(d => d.connected)
    readonly property var profiles: ({"performance": Tr.t("controlCenter.wattage"), "balanced": Tr.t("controlCenter.balance"), "power-saver": Tr.t("common.powerSaver")})
    readonly property var titles: [Tr.t("common.centerControls"), Tr.t("common.network"), Tr.t("controlCenter.powerBrightness"), "Bluetooth", Tr.t("common.volume"), Tr.t("controlCenter.session"), Tr.t("common.systemLoad")]
    signal closePanel
    spacing: 10
    SystemActions {
        id: system
        onLockRequested: { center.link.lockRequested(); center.closePanel(); }
        executable: center.link.executable
    }
    readonly property DisplayLevels backlight: service.backlight
    function refresh(): void {
        system.loadProfiles();
        center.backlight.readCache();
    }
    function reset(): void {
        if (discovery && service.adapter)
            service.adapter.discovering = false;
        discovery = false;
        system.errorText = "";
    }
    onPageChanged: {
        reset();
        if (page === 1) {
            wg.refresh();
            rawline.inspect();
            center.service.sakura.refresh();
        }
        scroll.contentY = 0;
        if (sessionActive && !Tokens.reducedMotion)
            revealPage.restart();
    }
    NumberAnimation {
        id: revealPage
        target: body
        property: "opacity"
        from: 0.1
        to: 1
        duration: Tokens.expressive ? Tokens.effectDefault : Tokens.revealMotion
        easing.type: Easing.OutCubic
    }
    Component.onDestruction: reset()
    component LabelText: Text {
        textFormat: Text.PlainText
        font.family: Tokens.uiFont
        color: Tokens.text
        font.pixelSize: Tokens.body
        elide: Text.ElideRight
    }
    component Caption: LabelText {
        color: Tokens.muted
        font.pixelSize: Tokens.caption
        Layout.fillWidth: true
    }
    component Action: ActionButton { Layout.fillWidth: true; Layout.minimumWidth: 0; implicitHeight: 34 }
    component Tile: Action {
        id: tile
        required property string glyph
        property string detail: ""
        property bool more: true
        implicitHeight: Tokens.expressive ? 68 + Math.max(0, Tokens.delta * 2) : 52
        property real rounding: Tokens.expressive
            ? Tokens.corner(down ? 12 : selected ? 32 : 19) : Tokens.radius
        property real stateOpacity: !Tokens.expressive ? 0 : down || visualFocus ? .10 : hovered ? .08 : 0
        Behavior on stateOpacity { NumberAnimation { duration: Tokens.expressive ? Tokens.effectFast : Tokens.fade } }
        readonly property color plate: Qt.tint(selected ? Tokens.accent : Tokens.surfaceHigh,
            Qt.alpha(selected ? Tokens.accentInk : Tokens.text, stateOpacity))
        Behavior on rounding {
            enabled: Tokens.expressive && !Tokens.reducedMotion
            SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: 0.1 }
        }
        Layout.preferredWidth: 1
        Accessible.name: text + (detail ? " · " + detail : "")
        background: Rectangle {
            radius: tile.rounding
            color: Tokens.expressive ? tile.plate
                : tile.down ? Tokens.selected : tile.selected ? Tokens.panelSelection : Qt.alpha(Tokens.text, tile.hovered ? 0.18 : 0.09)
            border.width: Tokens.expressive ? (tile.visualFocus ? 2 : 0) : tile.visualFocus || tile.hovered ? 1 : 0
            border.color: Tokens.expressive ? (tile.selected ? Tokens.accentInk : Tokens.focusRing) : Tokens.divider
            Behavior on color { enabled: !Tokens.expressive; ColorAnimation { duration: Tokens.fade } }
        }
        contentItem: Loader {
            sourceComponent: Tokens.expressive ? expressiveTile : standardTile
        }
        Component {
            id: expressiveTile
            ExpressiveTile {
                buttonIcon: tile.glyph
                name: tile.text
                statusText: tile.detail
                selected: tile.selected
                hovered: tile.hovered
                pressed: tile.down
            }
        }
        Component {
            id: standardTile
            RowLayout {
                spacing: 7
                Glyph { kind: tile.glyph; muted: false }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    LabelText {
                        id: label
                        Hint { parent: tile; showing: tile.hovered && label.truncated; text: tile.text }
                        Layout.fillWidth: true
                        text: tile.text
                        font.pixelSize: Tokens.label
                        font.weight: Font.Medium
                    }
                    Caption { visible: !!tile.detail; text: tile.detail }
                }
                Glyph { visible: tile.more; kind: "next"; muted: false; scale: 0.75 }
            }
        }
    }
    component ModeTile: Rectangle {
        id: card
        required property string glyph
        required property string title
        required property string detail
        required property bool selected
        required property string settingsLabel
        required property int settingsPage
        property string hint: ""
        property bool binary: false
        property alias primary: mainButton
        property alias settings: arrowButton
        signal activated()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: mainButton.implicitHeight
        radius: mainButton.rounding
        color: Tokens.expressive ? mainButton.plate : selected ? Tokens.panelSelection : Qt.alpha(Tokens.text, 0.09)
        Behavior on color { enabled: !Tokens.expressive; ColorAnimation { duration: Tokens.fade } }
        Tile {
            id: mainButton
            rightPadding: 3
            anchors { left: parent.left; right: arrowButton.left; top: parent.top; bottom: parent.bottom }
            more: false
            glyph: card.glyph
            text: card.title
            detail: card.detail
            selected: card.selected
            enabled: center.link.ready && !center.link.needsUpdate
            Accessible.role: card.binary ? Accessible.CheckBox : Accessible.Button
            Accessible.description: card.hint
            Hint { showing: mainButton.hovered && !!card.hint; text: card.hint }
            background: Rectangle {
                radius: mainButton.rounding
                color: Tokens.expressive ? "transparent" : mainButton.down ? Tokens.selected : mainButton.hovered ? Tokens.hover : "transparent"
                border.width: mainButton.visualFocus ? (Tokens.expressive ? 2 : 1) : 0
                border.color: Tokens.expressive && mainButton.selected ? Tokens.accentInk : Tokens.focusRing
            }
            onClicked: card.activated()
        }
        Rectangle {
            anchors.right: arrowButton.left
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 22
            color: Tokens.expressive
                ? (card.selected ? Qt.alpha(Tokens.accentInk, 0.35) : Tokens.outlineVariant)
                : Tokens.divider
        }
        PanelIcon {
            id: arrowButton
            contentItem: Item {
                Glyph {
                    anchors.centerIn: parent
                    kind: arrowButton.glyph
                    ink: Tokens.expressive && card.selected ? Tokens.accentInk : Tokens.text
                }
            }
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: Math.max(Tokens.expressive ? 36 : 24, Math.round(card.width / 10))
            stateInk: card.selected ? Tokens.accentInk : Tokens.text
            glyph: "next"
            text: card.settingsLabel
            onClicked: {
                center.closePanel();
                center.link.openSettingField(card.settingsPage, "", -1);
            }
        }
    }
    RowLayout {
        id: header
        Layout.fillWidth: true
        PanelIcon {
            visible: center.page !== 0
            glyph: "back"
            text: Tr.t("common.back")
            onClicked: center.page = 0
        }
        LabelText {
            text: center.titles[center.page] ?? ""
            font.family: Tokens.headingFont
            font.weight: Font.DemiBold
            font.pixelSize: Tokens.title + (Tokens.expressive ? 5 : 0)
            Layout.fillWidth: true
        }
        PanelIcon {
            id: settingsButton
            glyph: "settings"
            text: Tr.t("common.openSettingsHoshira")
            onClicked: {
                center.closePanel();
                if (center.page === 1) center.link.openNetworkSettings();
                else center.link.openSettings();
            }
        }
        PanelIcon {
            glyph: "close"
            text: Tr.t("common.close")
            onClicked: center.closePanel()
        }
    }
    Flickable {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: Math.ceil(body.implicitHeight)
        Layout.minimumHeight: 0
        interactive: contentHeight > height
        clip: true
        contentWidth: width
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: scroll.interactive ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }
        ColumnLayout {
            id: body
            width: scroll.width - (scroll.contentHeight > scroll.height ? 8 : 0)
            spacing: 10
            ColumnLayout {
                visible: center.page === 0
                Layout.fillWidth: true
                spacing: 10
                GridLayout {
                    columns: 2
                    columnSpacing: Tokens.expressive ? 6 : 10
                    rowSpacing: Tokens.expressive ? 6 : 10
                    Layout.fillWidth: true
                    Tile {
                        glyph: center.network?.icon ?? "wifi"
                        text: center.network?.title ?? Tr.t("common.network")
                        detail: center.network?.value ?? Tr.t("common.offline")
                        selected: !!center.network
                        onClicked: center.page = 1
                    }
                    Tile {
                        glyph: "bluetooth"
                        text: Tr.t("display.bluetooth")
                        detail: !center.service.adapter ? Tr.t("common.noAdapter") : center.bluetooth?.name ?? (selected ? Tr.t("common.enabledMasculine") : Tr.t("common.offMasculine"))
                        selected: !!center.service.adapter?.enabled
                        onClicked: center.page = 3
                    }
                    Tile {
                        glyph: "quiet"
                        text: Tr.t("common.doNotDisturb")
                        detail: !center.notices.own ? Tr.t("controlCenter.service") : center.notices.scheduled ? Tr.t("common.scheduled")
                            : center.notices.temporary ? Tr.t("controlCenter.untilPrefix") + Qt.formatTime(new Date(center.link.quietUntil), "HH:mm")
                            : selected ? Tr.t("common.enabled") : Tr.t("common.off")
                        more: false
                        enabled: center.notices.own && center.link.ready && !center.notices.scheduled
                        selected: center.notices.own ? center.notices.quiet : center.service.inhibited === true
                        onClicked: center.notices.toggleQuiet()
                    }
                    Tile {
                        glyph: system.current === "power-saver" ? "leaf" : center.service.charging ? "charge" : "battery"
                        text: Tr.t("controlCenter.power")
                        detail: center.awake.active ? Tr.t("controlCenter.withoutUntil") + center.awake.deadline : [center.service.present ? center.service.percent + " %" : "", center.profiles[system.current]].filter(Boolean).join(" · ") || Tr.t("common.brightness")
                        selected: center.awake.active || system.current === "power-saver"
                        onClicked: center.page = 2
                    }
                    ModeTile {
                        id: nightTile
                        visible: center.link.coreApi >= 35
                        glyph: "night_light"
                        title: Tr.t("common.nightLight")
                        detail: center.link.nightStatus
                        binary: true
                        selected: !!center.link.nightLight.active
                        hint: center.link.nightLight.error || ""
                        settingsLabel: Tr.t("controlCenter.configureNightLight")
                        settingsPage: Nav.nightLight
                        onActivated: center.link.toggleNightLight()
                    }
                    ModeTile {
                        id: gameTile
                        readonly property string mode: center.link.preferences.game_mode ?? "off"
                        visible: center.link.coreApi >= 9
                        glyph: "game"
                        title: Tr.t("common.gameMode")
                        detail: mode === "auto" ? Tr.t("common.auto") : mode === "on" ? Tr.t("common.enabledMasculine") : Tr.t("common.offMasculine")
                        selected: center.link.gameActive
                        hint: mode === "auto" ? center.link.gameStatus : ""
                        settingsLabel: Tr.t("controlCenter.configureGameMode")
                        settingsPage: Nav.games
                        onActivated: center.link.setOption("game_mode", mode === "on" ? "off" : mode === "off" ? "auto" : "on")
                    }
                }
                Loader {
                    Layout.fillWidth: true
                    active: center.page === 0 && center.sessionActive
                    visible: !!(item as PhoneCards)?.count
                    sourceComponent: PhoneCards {
                        executable: center.link.executable
                        anonymous: center.link.privateOn(center.outputName)
                        onOpenSettings: {
                            center.closePanel();
                            center.link.openSettingField(Nav.phone, "", -1);
                        }
                    }
                }
                Rectangle {
                    id: group
                    readonly property int inset: Tokens.expressive ? 10 : 0
                    Layout.fillWidth: true
                    Layout.topMargin: 3
                    implicitHeight: levels.implicitHeight + 2 * inset
                    radius: Tokens.expressive ? Tokens.corner(24) : 0
                    color: Tokens.expressive ? Tokens.surfaceLow : "transparent"
                    ColumnLayout {
                        id: levels
                        anchors.fill: parent
                        anchors.margins: group.inset
                        spacing: Tokens.expressive ? 7 : 5
                        Repeater {
                            model: 2
                            RowLayout {
                                id: channel
                                required property int index
                                readonly property bool input: index === 1
                                readonly property var node: input ? center.audio.microphone : center.audio.sink
                                readonly property bool available: input ? center.audio.inputAvailable : center.audio.available
                                readonly property bool muted: input ? center.audio.inputMuted : center.audio.muted
                                readonly property real level: available ? node.audio.volume : 0
                                readonly property string title: input ? Tr.t("common.microphone") : Tr.t("common.sound")
                                Layout.fillWidth: true
                                PanelIcon {
                                    glyph: channel.input ? "mic" : "sound"
                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.NoButton
                                        enabled: !channel.input && channel.available
                                        onWheel: event => center.audio.scrollVolume(event.angleDelta.y)
                                    }
                                    muted: channel.muted
                                    enabled: channel.available
                                    text: channel.title + (channel.muted ? Tr.t("common.enableSuffix") : Tr.t("common.disableSuffix"))
                                    onClicked: channel.input ? center.audio.toggleInput() : center.audio.toggleMuted()
                                }
                                LevelSlider {
                                    Layout.fillWidth: true
                                    enabled: channel.available
                                    value: channel.level
                                    Accessible.name: channel.title
                                    onMoved: channel.input ? center.audio.inputVolume(value) : center.audio.setVolume(value)
                                }
                                ValueButton {
                                    text: channel.available ? Math.round(channel.level * 100) + " %" : "—"
                                    onClicked: center.page = 4
                                    Accessible.name: channel.title + Tr.t("controlCenter.selectionDevices")
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            PanelIcon {
                                glyph: "brightness"
                                text: Tr.t("controlCenter.displayBrightness")
                                onClicked: center.page = 2
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.NoButton
                                    onWheel: event => event.accepted = quickLight.scroll(event.angleDelta.y, event.pixelDelta.y)
                                }
                            }
                            BrightnessSlider { id: quickLight; backlight: center.backlight; output: center.outputName }
                            ValueButton {
                                text: quickLight.label
                                onClicked: center.page = 2
                                Accessible.name: Tr.t("controlCenter.displaysBrightness")
                            }
                        }
                        Caption {
                            Layout.fillWidth: true
                            visible: !!center.backlight.errorText
                            text: center.backlight.errorText
                            wrapMode: Text.Wrap
                            color: Tokens.warning
                        }
                    }
                }
                Rectangle { visible: !Tokens.expressive; Layout.fillWidth: true; implicitHeight: 1; color: Tokens.divider }
                RowLayout {
                    Layout.fillWidth: true
                    ActionButton {
                        id: history
                        Layout.fillWidth: true
                        text: Tr.t("common.notifications")
                        onClicked: { center.closePanel(); center.notices.openCenter(center.outputName); }
                        background: Rectangle {
                            radius: Tokens.expressive ? Tokens.corner(history.down ? 12 : 20) : Tokens.radius
                            color: Tokens.expressive ? Qt.tint(Tokens.secondaryContainer,
                                Qt.alpha(Tokens.secondaryContainerInk, history.down ? .14 : history.hovered ? .08 : 0))
                                : history.hovered || history.visualFocus ? Tokens.hover : "transparent"
                            border.width: Tokens.expressive && history.visualFocus ? 2 : 0
                            border.color: Tokens.focusRing
                        }
                        contentItem: RowLayout {
                            spacing: Tokens.gap
                            Glyph { kind: "bell"; muted: false; ink: Tokens.expressive ? Tokens.secondaryContainerInk : Tokens.text }
                            LabelText { text: history.text; color: Tokens.expressive ? Tokens.secondaryContainerInk : Tokens.text }
                            Rectangle {
                                visible: center.link.unreadCount > 0
                                implicitHeight: 22
                                implicitWidth: Math.max(22, count.implicitWidth + 10)
                                radius: 11
                                color: Tokens.expressive ? Tokens.accent : Tokens.panelSelection
                                LabelText {
                                    id: count
                                    color: Tokens.expressive ? Tokens.accentInk : Tokens.text
                                    anchors.centerIn: parent
                                    font.family: Tokens.numberFont
                                    text: center.link.unreadCount
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }
                    }
                    Rectangle { implicitWidth: 1; implicitHeight: 19; color: Tokens.divider }
                    PanelIcon {
                        id: performanceButton
                        glyph: "performance"
                        text: Tr.t("common.systemLoad")
                        onClicked: center.page = 6
                    }
                    PanelIcon { glyph: "power"; text: Tr.t("controlCenter.actions"); onClicked: center.page = 5 }
                }
            }
            NetworkQuickPage {
                availableHeight: center.maximumHeight - header.implicitHeight - center.spacing
                visible: center.page === 1
                Layout.fillWidth: true
                service: center.service
                onConfigure: section => {
                    center.closePanel();
                    center.link.openSettingField(16, section, -1);
                }
            }
            BluetoothQuickPage {
                visible: center.page === 3
                Layout.fillWidth: true
                service: center.service
                scanning: center.discovery
                onScanRequested: {
                    center.discovery = !center.discovery;
                    center.service.adapter.discovering = center.discovery;
                }
                onPoweredChanged: if (!powered && center.discovery) center.reset()
            }
            ColumnLayout {
                visible: center.page === 2
                Layout.fillWidth: true
                Caption {
                    text: center.service.present ? Tr.t("controlCenter.batteryPrefix") + center.service.percent + " %" + (center.service.charging ? Tr.t("common.charging") : "") : Tr.t("controlCenter.profile")
                }
                RowLayout {
                    enabled: !system.busy
                    Repeater {
                        model: system.profiles
                        Action {
                            required property string modelData
                            text: center.profiles[modelData]
                            selected: system.current === modelData
                            onClicked: system.profile(modelData)
                        }
                    }
                }
                Caption {
                    visible: !!system.errorText
                    text: system.errorText
                    color: Tokens.warning
                    wrapMode: Text.Wrap
                }
                RowLayout {
                    Layout.fillWidth: true
                    LabelText {
                        Layout.fillWidth: true
                        text: center.awake.active ? Tr.t("controlCenter.until") + center.awake.deadline : Tr.t("controlCenter.stayAwake")
                        color: center.awake.active ? Tokens.accent : Tokens.text
                    }
                    ActionButton {
                        visible: center.awake.active
                        enabled: !center.awake.busy
                        text: Tr.t("common.cancelAction")
                        onClicked: center.awake.stop()
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    enabled: !center.awake.busy
                    Repeater {
                        model: [30,60,120]
                        Action {
                            required property int modelData
                            text: (center.awake.active ? "+" : "") + modelData + Tr.t("common.minutes")
                            onClicked: center.awake.hold(modelData)
                        }
                    }
                }
                RowLayout {
                    visible: !!center.link.preferences.idle_screen_minutes
                    Layout.fillWidth: true
                    LabelText { Layout.fillWidth: true; text: Tr.t("controlCenter.screenTime"); wrapMode: Text.Wrap }
                    QuickSwitch {
                        text: Tr.t("controlCenter.screenTime")
                        checkedState: center.awake.keepScreen
                        onClicked: center.awake.keepScreen = !center.awake.keepScreen
                    }
                }
                Caption {
                    text: center.awake.issue || (center.awake.busy ? Tr.t("common.updating") : Tr.t("controlCenter.normalAutoLock"))
                    color: center.awake.issue ? Tokens.warning : Tokens.muted
                    wrapMode: Text.Wrap
                }
                RowLayout {
                    LabelText { Layout.fillWidth: true; text: Tr.t("controlCenter.displayBrightness") }
                    ActionButton {
                        text: center.backlight.writing ? Tr.t("common.saving") : center.backlight.busy ? Tr.t("controlCenter.reading")
                            : center.backlight.errorText ? Tr.t("common.retry") : center.backlight.displays.length ? Tr.t("common.refresh") : Tr.t("controlCenter.readBrightness")
                        enabled: !!center.link.executable && !center.backlight.busy
                        onClicked: center.backlight.probe()
                    }
                }
                Repeater {
                    model: center.backlight.outputs
                    ColumnLayout {
                        id: display
                        required property var modelData
                        Layout.fillWidth: true
                        LabelText {
                            font.family: Tokens.numberFont
                            text: display.modelData + "  ·  " + light.label
                        }
                        BrightnessSlider { id: light; backlight: center.backlight; output: display.modelData }
                    }
                }
                Caption {
                    visible: !!center.backlight.errorText
                    text: center.backlight.errorText
                    wrapMode: Text.Wrap
                    color: Tokens.warning
                }
            }
            Loader {
                active: center.page === 4
                visible: active
                Layout.fillWidth: true
                sourceComponent: SoundPage { audio: center.audio }
            }
            Loader {
                active: center.page === 6
                visible: active
                Layout.fillWidth: true
                sourceComponent: PerformancePage { link: center.notices.link }
            }
            ColumnLayout {
                visible: center.page === 5
                Layout.fillWidth: true
                spacing: 12
                Caption {
                    text: Tr.t("controlCenter.holdDuration")
                    horizontalAlignment: Text.AlignHCenter
                }
                GridLayout {
                    columns: 2
                    rowSpacing: 10
                    columnSpacing: 10
                    Layout.fillWidth: true
                    Repeater {
                        model: [
                            [Tr.t("controlCenter.lock"), "lock", "lock"], [Tr.t("common.sleep"), "suspend", "quiet"],
                            [Tr.t("common.restart"), "reboot", "reboot"], [Tr.t("controlCenter.shutdown"), "poweroff", "power"],
                            [Tr.t("controlCenter.logOut"), "logout", "logout"]
                        ]
                        HoldAction {
                            required property var modelData
                            Layout.columnSpan: modelData[1] === "logout" ? 2 : 1
                            enabled: center.sessionActive && !system.busy
                            glyph: modelData[2]
                            text: modelData[0]
                            onHeld: {
                                if (modelData[1] === "suspend" && (center.awake.active || center.awake.busy)) {
                                    center.suspendRequested = true;
                                    center.awake.stop();
                                } else system.session(modelData[1]);
                            }
                        }
                    }
                }
                Caption {
                    visible: system.operation !== "profiles" && !!system.errorText
                    text: system.errorText
                    color: Tokens.warning
                    wrapMode: Text.Wrap
                }
            }
        }
    }
    component ValueButton: ActionButton {
        id: valueButton
        implicitWidth: 66 + Tokens.delta * 3
        implicitHeight: 34
        leftPadding: 0
        rightPadding: 0
        background: Rectangle {
            radius: Tokens.radius
            color: valueButton.hovered || valueButton.visualFocus ? Tokens.hover : "transparent"
        }
        contentItem: RowLayout {
            spacing: 0
            LabelText {
                Layout.fillWidth: true
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.label
                horizontalAlignment: Text.AlignRight
                text: valueButton.text
            }
            Glyph { kind: "next"; muted: false; scale: 0.65 }
        }
    }
}
