pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtCore
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property WireGuard wireguard
    required property Throne throne
    required property NGate ngate
    spacing: 16
    Component.onCompleted: wireguard.refresh()
    PathPicker {
        id: picker
        imageTitle: "Добавить профиль WireGuard"
        extensions: ["*.conf"]
        previewImages: false
        onChosen: location => page.wireguard.importProfile(pathOf(location))
    }
    SettingsGroup {
        heading: "WireGuard"
        icon: "lock"
        description: "Выберите профиль для кнопки в центре управления. При импорте подключение и автозапуск выключены."
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            ActionButton {
                text: "Добавить профиль"
                leadingGlyph: "plus"
                selected: true
                enabled: page.wireguard.canChoose
                onClicked: picker.browse(StandardPaths.writableLocation(StandardPaths.DownloadLocation), false)
            }
            ActionButton {
                text: "Обновить"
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
                if (wg.busy) return "Запрос к NetworkManager…";
                if (wg.error) return wg.error;
                if (!wg.profiles.length) return "Добавьте файл .conf от поставщика VPN.";
                if (!wg.selected && wg.preferred) return "Выбранный профиль недоступен. Выберите другой.";
                if (!wg.selected) return "Выберите профиль для быстрого подключения.";
                return "";
            }
        }
        Repeater {
            model: page.wireguard.profiles
            RowLayout {
                id: row
                required property var modelData
                readonly property bool chosen: page.wireguard.selected?.uuid === modelData.uuid
                Layout.fillWidth: true
                spacing: 10
                ActionButton {
                    id: profileButton
                    Layout.fillWidth: true
                    Layout.minimumWidth: 90
                    selected: row.chosen
                    leadingGlyph: row.chosen ? "check" : ""
                    text: row.modelData.name
                    enabled: page.wireguard.canChoose
                    onClicked: page.wireguard.choose(row.modelData.uuid)
                    Hint { showing: profileButton.hovered; text: row.modelData.name + " · " + row.modelData.uuid.slice(0,8) }
                }
                PageText {
                    text: row.modelData.changing ? "Ожидание" : row.modelData.active ? "Подключён" : "Отключён"
                    color: row.modelData.active ? Tokens.accent : Tokens.muted
                }
            }
        }
        ActionButton {
            visible: !!page.wireguard.selected
            enabled: page.wireguard.canToggle
            text: page.wireguard.active ? "Отключить" : "Подключить"
            onClicked: page.wireguard.toggle()
        }
    }
    RawlineSettings { throne: page.throne; link: page.wireguard.link }
    NGateSettings { vpn: page.ngate }
}
