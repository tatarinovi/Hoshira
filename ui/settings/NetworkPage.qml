pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtCore
import "../design"
import "../services"

ColumnLayout {
    id: page
    signal openPhone()
    required property WireGuard wireguard
    required property Throne throne
    required property NGate ngate
    spacing: 16
    Component.onCompleted: wireguard.refresh()
    PathPicker {
        id: picker
        imageTitle: Tr.t("networkPage.addProfileWireguard")
        extensions: ["*.conf"]
        previewImages: false
        onChosen: location => page.wireguard.importProfile(pathOf(location))
    }
    PhoneNetwork {
        onDevices: page.openPhone()
        onActiveChanged: if (active) page.wireguard.link.phone.attach()
    }
    SettingsGroup {
        heading: Tr.t("display.wireGuard")
        icon: "lock"
        description: Tr.t("networkPage.confWithout")
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ActionButton {
                text: Tr.t("networkPage.addProfile")
                leadingGlyph: "plus"
                selected: !page.wireguard.profiles.length
                enabled: page.wireguard.canChoose
                onClicked: picker.browse(StandardPaths.writableLocation(StandardPaths.DownloadLocation), false)
            }
            ActionButton {
                text: Tr.t("common.refresh")
                enabled: !page.wireguard.busy
                onClicked: page.wireguard.refresh()
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: !!text
            wrapMode: Text.Wrap
            color: page.wireguard.error ? Tokens.warning : Tokens.muted
            text: {
                const wg = page.wireguard;
                if (wg.busy) return Tr.t("networkPage.networkmanager");
                if (wg.error) return wg.error;
                if (!wg.profiles.length) return "";
                if (!wg.selected && wg.preferred) return Tr.t("networkPage.profileUnavailableSelect");
                return wg.selected ? Tr.t("networkPage.profileControls") : Tr.t("networkPage.selectProfileCenterControls");
            }
        }
        Repeater {
            model: page.wireguard.profiles
            RowLayout {
                id: row
                required property var modelData
                readonly property bool chosen: page.wireguard.selected?.uuid === modelData.uuid
                Layout.fillWidth: true
                spacing: 8
                ActionButton {
                    id: profileButton
                    Layout.fillWidth: true
                    Layout.minimumWidth: 90
                    selected: row.chosen
                    leadingGlyph: row.chosen ? "check" : ""
                    text: row.modelData.name
                    enabled: page.wireguard.canChoose
                    onClicked: page.wireguard.choose(row.modelData.uuid)
                    Hint { showing: profileButton.hovered || profileButton.visualFocus; text: row.modelData.name + " · " + row.modelData.uuid.slice(0,8) }
                }
                PageText {
                    text: row.modelData.changing ? Tr.t("networkPage.waiting") : row.modelData.active ? Tr.t("common.connected") : Tr.t("common.disabledMasculine")
                    color: row.modelData.active ? Tokens.accent : Tokens.muted
                }
            }
        }
        ActionButton {
            visible: !!page.wireguard.selected
            enabled: page.wireguard.canToggle
            text: page.wireguard.active ? Tr.t("common.disable") : Tr.t("common.connect")
            onClicked: page.wireguard.toggle()
        }
    }
    RawlineSettings { throne: page.throne; link: page.wireguard.link }
    NGateSettings { vpn: page.ngate }
}
