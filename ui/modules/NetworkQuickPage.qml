pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: page
    required property var service
    signal configure(string section)
    readonly property var sakura: service.sakura
    readonly property var ng: service.ngate
    readonly property var wg: service.wireguard
    readonly property var rawline: service.throne
    readonly property var current: service.accessPoints.find(ap => ap.connected)
    readonly property bool wifiReady: !!service.wifi && service.canWifi && service.wifiEnabled
    property bool expanded: false
    property var selected: null
    // Let the layout shrink only the long lists when the monitor is full.
    required property real availableHeight
    Layout.maximumHeight: Math.max(Layout.minimumHeight, availableHeight)
    spacing: 8

    function forgetPassword(): void {
        password.clear();
        selected = null;
    }
    function connectSelected(): void {
        if (!selected || selected.stateChanging || !password.text.length) return;
        service.join(selected, password.text);
        forgetPassword();
    }
    onVisibleChanged: if (!visible) expanded = false
    onWifiReadyChanged: if (!wifiReady) expanded = false
    onExpandedChanged: {
        service.refreshWifi(expanded);
        if (!expanded) forgetPassword();
    }
    Component.onDestruction: if (expanded && service) service.refreshWifi(false)

    component LabelText: Text {
        textFormat: Text.PlainText
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.label
        color: Tokens.text
        elide: Text.ElideRight
    }
    component ConnectionHelp: RowLayout {
        id: help
        required property string message
        required property string section
        visible: !!message
        Layout.fillWidth: true
        LabelText {
            text: help.message
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            color: Tokens.warning
            wrapMode: Text.Wrap
            font.pixelSize: Tokens.caption
        }
        ActionButton {
            objectName: "configure-" + help.section
            text: Tr.t("networkQuickPage.settingsNetwork")
            Accessible.name: Tr.t("networkQuickPage.openSettingsNetwork") + help.section
            onClicked: page.configure(help.section)
        }
    }
    component Entry: QuickCard {
        id: entry
        required property string title
        required property string icon
        required property string detail
        required property bool checkedState
        required property bool allowed
        property bool wifi: false
        property bool vpn: false
        property bool agent: false
        readonly property bool hasChip: vpn || agent
        property string toggleName: ""
        signal switched()
        Layout.fillWidth: true
        implicitHeight: (hasChip ? 48 : 44) + Tokens.delta
        highlighted: vpn && checkedState
        hovered: info.hovered
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 9
            ActionButton {
                id: info
                objectName: entry.wifi ? "wifiExpand" : ""
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                enabled: entry.wifi ? page.wifiReady : entry.allowed
                padding: 0
                leftPadding: 0
                rightPadding: 0
                text: entry.title + " · " + entry.detail
                background: Rectangle { color: "transparent"; radius: Tokens.radius; border.width: info.visualFocus ? 1 : 0; border.color: Tokens.accent }
                onClicked: if (entry.wifi) page.expanded = !page.expanded; else entry.switched()
                contentItem: RowLayout {
                    spacing: 10
                    Glyph { kind: entry.icon; size: 20; ink: entry.checkedState ? Tokens.accent : Tokens.muted }
                    LabelText { text: entry.title; font.weight: Font.Medium }
                    LabelText {
                        id: detail
                        text: entry.detail
                        Layout.minimumWidth: 0
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignRight
                        color: Tokens.muted
                        font.pixelSize: Tokens.caption
                    }
                    Glyph { visible: entry.wifi; kind: page.expanded ? "up" : "down"; size: 16; muted: true }
                }
                Hint { showing: info.hovered && detail.truncated; text: entry.detail }
            }
            ActionButton {
                id: chip
                objectName: entry.agent ? "sakuraToggle" : entry.vpn ? "tunToggle" : ""
                visible: entry.hasChip
                enabled: entry.agent ? !page.sakura.busy && !page.ng.busy : entry.allowed
                text: entry.agent ? Tr.t("networkQuickPage.services") : "TUN"
                selected: entry.agent ? page.sakura.active : page.rawline.available && page.rawline.tunEnabled
                Accessible.name: entry.agent ? page.sakura.names : Tr.t("networkQuickPage.modeTun")
                Accessible.role: Accessible.CheckBox
                Accessible.checked: selected
                implicitWidth: Math.max(entry.agent ? 90 : 62, contentItem.implicitWidth + 30)
                implicitHeight: 27
                leftPadding: selected ? 23 : 7
                rightPadding: 7
                background: Rectangle {
                    radius: Tokens.corner(9)
                    color: Tokens.expressive ? (chip.selected ? Tokens.secondaryContainer : chip.hovered ? Tokens.surfaceHighest : Tokens.surfaceHigh) : Qt.alpha(chip.selected ? Tokens.accent : Tokens.text, chip.hovered ? 0.26 : chip.selected ? 0.18 : 0.08)
                    border.color: Tokens.accent
                    border.width: chip.visualFocus ? 1 : 0
                    Glyph { x: 6; anchors.verticalCenter: parent.verticalCenter; visible: chip.selected; kind: "check"; ink: Tokens.accent; size: 14 }
                }
                contentItem: LabelText { text: chip.text; font.pixelSize: Tokens.caption; color: chip.selected ? Tokens.accent : Tokens.muted; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                onClicked: {
                    if (!entry.agent) page.rawline.setTunEnabled(!page.rawline.tunEnabled);
                    else if ((page.ng.active || !page.ng.known) && (page.sakura.active || page.sakura.partial))
                        page.sakura.error = Tr.t("networkQuickPage.firstCheckVpnNgate");
                    else page.sakura.toggle();
                }
                Hint {
                    showing: chip.hovered
                    text: !entry.agent ? Tr.t("networkQuickPage.switchModeConnectionRawline")
                        : (chip.selected || page.sakura.partial ? Tr.t("networkQuickPage.stop") : Tr.t("common.launchPrefix")) + page.sakura.names
                }
            }
            Rectangle { visible: entry.hasChip || entry.wifi; implicitWidth: 1; implicitHeight: 20; color: Tokens.divider }
            QuickSwitch {
                objectName: entry.toggleName
                enabled: entry.allowed
                text: entry.title
                checkedState: entry.checkedState
                onClicked: entry.switched()
            }
        }
    }
    Repeater {
        model: page.service.wired
        Entry {
            required property var modelData
            title: Tr.t("display.ethernet")
            icon: "wired"
            detail: modelData.name
            checkedState: modelData.connected
            allowed: checkedState || !!modelData.network
            onSwitched: page.service.wiredAction(modelData)
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: !!page.service.wifi
        spacing: 0
        Entry {
            wifi: true
            title: Tr.t("display.wifi")
            icon: "wifi"
            toggleName: "wifiToggle"
            checkedState: page.wifiReady
            allowed: page.service.canWifi
            detail: !allowed ? Tr.t("networkQuickPage.blocked") : !checkedState ? Tr.t("common.offMasculine") : page.current?.name || Tr.t("common.offline")
            onSwitched: page.service.toggleWifi()
            bottomLeftRadius: page.expanded ? 0 : radius
            bottomRightRadius: page.expanded ? 0 : radius
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: networks.Layout.minimumHeight + 10
            visible: page.expanded
            implicitHeight: networks.implicitHeight + 10
            color: Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.text, 0.065)
            bottomLeftRadius: Tokens.radius
            bottomRightRadius: Tokens.radius
            ColumnLayout {
                id: networks
                x: 10
                width: parent.width - 20
                height: parent.height - 10
                spacing: 4
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Tokens.divider }
                LabelText {
                    visible: !points.count
                    text: Tr.t("networkQuickPage.search")
                    color: Tokens.muted
                    Layout.preferredHeight: 32
                    verticalAlignment: Text.AlignVCenter
                }
                ListView {
                    id: points
                    objectName: "wifiNetworks"
                    layer.enabled: GraphicsInfo.api === GraphicsInfo.Software && page.expanded
                    Layout.fillWidth: true
                    readonly property int rowSize: 35 + Tokens.delta
                    Layout.fillHeight: true
                    Layout.preferredHeight: count * rowSize
                    Layout.minimumHeight: Math.min(count, 1) * rowSize
                    interactive: contentHeight > height
                    model: page.expanded ? page.service.accessPoints : []
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}
                    onModelChanged: if (page.selected && !model.includes(page.selected)) page.forgetPassword()
                    delegate: ActionButton {
                        id: ap
                        required property var modelData
                        width: points.width - (points.contentHeight > points.height ? 10 : 0)
                        height: points.rowSize
                        enabled: !modelData.stateChanging
                        selected: modelData.connected || page.selected === modelData
                        text: modelData.name || Tr.t("networkQuickPage.network")
                        leftPadding: 4
                        rightPadding: 4
                        onClicked: {
                            const same = page.selected === modelData;
                            page.forgetPassword();
                            if (same) return;
                            if (page.service.needsKey(modelData)) {
                                page.selected = modelData;
                                points.positionViewAtIndex(index, ListView.Contain);
                                password.forceActiveFocus();
                            } else page.service.join(modelData, "");
                        }
                        required property int index
                        contentItem: RowLayout {
                            spacing: 10
                            Glyph { size: 18; kind: ap.modelData.signalStrength > 0.66 ? "wifi" : ap.modelData.signalStrength > 0.33 ? "wifiMedium" : "wifiWeak" }
                            LabelText { Layout.fillWidth: true; Layout.minimumWidth: 0; text: ap.text }
                            LabelText {
                                color: Tokens.muted
                                font.pixelSize: Tokens.caption
                                text: ap.modelData.stateChanging ? Tr.t("networkQuickPage.waiting") : ap.modelData.connected ? Tr.t("common.disable") : ap.modelData.known ? Tr.t("networkQuickPage.saved") : ""
                            }
                            Glyph { visible: page.service.securedWifi(ap.modelData); kind: "lock"; size: 15; muted: true }
                            Glyph { kind: ap.modelData.connected ? "check" : "next"; size: 15; muted: true }
                        }
                    }
                }
                RowLayout {
                    visible: !!page.selected
                    Field {
                        id: password
                        objectName: "wifiPassword"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        echoMode: TextInput.Password
                        passwordMaskDelay: 0
                        placeholderText: Tr.t("networkQuickPage.password") + (page.selected?.name ?? "")
                        onAccepted: page.connectSelected()
                        Keys.onEscapePressed: page.forgetPassword()
                    }
                    ActionButton {
                        text: Tr.t("common.connect")
                        enabled: !!password.text.length
                        onClicked: page.connectSelected()
                    }
                }
            }
        }
    }
    Entry {
        title: Tr.t("display.wireGuard")
        icon: "lock"
        toggleName: "wireguardToggle"
        checkedState: page.wg.available && page.wg.active
        allowed: page.wg.canToggle
        detail: page.wg.busy ? Tr.t("common.check") : !page.wg.available ? Tr.t("networkQuickPage.unavailable") : page.wg.selectedName || (page.wg.profiles?.length ? Tr.t("networkQuickPage.notChosen") : Tr.t("networkQuickPage.noProfile"))
        onSwitched: page.wg.toggle()
    }
    ConnectionHelp {
        section: "WireGuard"
        message: page.wg.error || (page.wg.available && !page.wg.busy && !page.wg.selectedName
            ? (page.wg.profiles?.length ? Tr.t("networkQuickPage.selectProfileWireguard") : Tr.t("networkQuickPage.profileWireguard")) : "")
    }
    Entry {
        title: Tr.t("display.rawline")
        icon: "shield"
        vpn: true
        toggleName: "rawlineToggle"
        checkedState: page.rawline.available && page.rawline.active
        allowed: page.rawline.available && !page.rawline.busy
        detail: page.rawline.busy ? Tr.t("common.check") : page.rawline.needsKey ? Tr.t("networkQuickPage.needKey") : !page.rawline.available ? (page.rawline.installed && !page.rawline.background ? Tr.t("networkQuickPage.stopped") : Tr.t("networkQuickPage.unavailable"))
            : checkedState ? page.rawline.profileName || Tr.t("common.connected") : Tr.t("common.offMasculine")
        onSwitched: page.rawline.toggle()
    }
    ConnectionHelp {
        section: "Rawline"
        message: page.rawline.error
    }
    ColumnLayout {
        visible: page.rawline.choices.length > 0
        Layout.fillWidth: true
        RowLayout {
            LabelText { Layout.fillWidth: true; text: Tr.t("networkQuickPage.selectProfileRawline") }
            ActionButton { text: Tr.t("common.cancel"); onClicked: page.rawline.choices = [] }
        }
        Field {
            id: profileFilter
            Layout.fillWidth: true
            placeholderText: Tr.t("networkQuickPage.searchProfile")
            onVisibleChanged: if (!visible) clear()
        }
        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: contentHeight
            Layout.minimumHeight: Math.min(contentHeight, 38)
            Layout.fillHeight: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            spacing: 3
            model: page.rawline.choices.filter(p => p.name.toLowerCase().includes(profileFilter.text.trim().toLowerCase()))
            ScrollBar.vertical: ScrollBar {}
            delegate: ActionButton {
                required property var modelData
                width: ListView.view.width - 10
                text: modelData.name + "  ·  #" + modelData.id
                enabled: !page.rawline.busy
                onClicked: page.rawline.chooseProfile(modelData.id)
            }
        }
    }
    Entry {
        visible: page.ng.available
        title: Tr.t("display.ngate")
        agent: page.sakura.available
        icon: "shield"
        toggleName: "ngateToggle"
        highlighted: checkedState
        checkedState: page.ng.active
        allowed: !page.ng.busy && !page.sakura.busy && (checkedState || !page.sakura.available || page.sakura.active)
        detail: !checkedState && page.sakura.available && !page.sakura.active ? Tr.t("networkQuickPage.servicesOff") : page.ng.detail
        onSwitched: {
            page.sakura.error = "";
            page.ng.toggle();
        }
    }
    ConnectionHelp {
        section: "CryptoPro NGate"
        message: [page.ng.error, page.sakura.error].filter(Boolean).join("\n")
    }
}
