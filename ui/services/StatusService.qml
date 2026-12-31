pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import "island"

Scope {
    id: root
    required property IslandMedia media
    required property Notices notices
    readonly property KeepAwake awake: KeepAwake {}
    readonly property WireGuard wireguard: WireGuard { link: root.notices.link }
    readonly property Throne throne: Throne {}
    readonly property NGate ngate: NGate {}
    readonly property Sakura sakura: Sakura {}
    required property string keyboard
    readonly property DisplayLevels backlight: DisplayLevels { executable: root.notices.link.executable }
    readonly property var networkModel: Networking.devices
    readonly property var networks: networkModel.values.filter(d => d.connected)
    property var bluezWatcher: null
    property bool bluezOwned: false
    Process {
        id: probe
        command: ["busctl", "--system", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameHasOwner", "s", "org.bluez"]
        stdout: StdioCollector {
            onStreamFinished: root.bluezOwned = text.trim() === "b true"
        }
    }
    component BluetoothSource: QtObject {
        readonly property var service: Bluetooth
    }
    Loader {
        id: bluez
        active: root.bluezWatcher ? root.bluezWatcher.registered : root.bluezOwned
        sourceComponent: BluetoothSource {}
    }
    readonly property var adapter: (bluez.item as BluetoothSource)?.service?.defaultAdapter ?? null
    readonly property var devices: adapter?.devices
    readonly property var battery: UPower.displayDevice
    readonly property bool present: !!battery?.ready && battery.isPresent
    readonly property bool charging: present && battery.state === UPowerDeviceState.Charging
    readonly property int percent: present ? Math.round(battery.percentage * 100) : 0

    // Optional session-bus reader. Never activate or replace the notification daemon.
    property var watcher: null
    property var notificationProperties: null
    readonly property var inhibited: notificationProperties?.properties?.Inhibited
    readonly property string notificationBus: "org.freedesktop.Notifications"
    function optionalDbus(type: string, options: var): var {
        const component = Qt.createComponent("org.kde.plasma.workspace.dbus", type);
        return component.status === Component.Ready ? component.createObject(root, options) : null;
    }
    Component.onCompleted: {
        watcher = optionalDbus("DBusServiceWatcher", { watchedService: notificationBus });
        // BusType.System on the optional Plasma D-Bus module.
        bluezWatcher = optionalDbus("DBusServiceWatcher", { busType: 1, watchedService: "org.bluez" });
        if (!bluezWatcher)
            probe.running = true;
    }
    readonly property bool registered: !!watcher?.registered
    onRegisteredChanged: {
        if (notificationProperties)
            notificationProperties.destroy();
        notificationProperties = registered ? optionalDbus("Properties", {
            service: notificationBus,
            iface: notificationBus,
            path: "/org/freedesktop/Notifications"
        }) : null;
    }
    function layoutLabel(name: string): string {
        const language = name.split(" (")[0];
        return ({
                "English": "EN",
                "Russian": "RU",
                "German": "DE",
                "Spanish": "ES",
                "French": "FR",
                "Ukrainian": "UA"
            })[language] ?? language.slice(0, 2).toUpperCase();
    }
    readonly property var wired: networkModel.values.filter(d => d.type === DeviceType.Wired)
    function wiredAction(device: var): void {
        if (device.connected)
            device.disconnect();
        else if (device.network)
            device.network.connect();
    }
    readonly property var wifi: networkModel.values.find(d => d.type === DeviceType.Wifi)
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool canWifi: Networking.wifiHardwareEnabled
    readonly property var accessPoints: wifi?.networks.values ?? []
    function toggleWifi(): void {
        Networking.wifiEnabled = !wifiEnabled;
    }
    function securedWifi(n: var): bool { return ![WifiSecurityType.Open, WifiSecurityType.Owe].includes(n.security); }
    function needsKey(n: var): bool {
        return !n.known && !n.connected && [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(n.security);
    }
    function join(n: var, password: string): void {
        if (n.connected)
            n.disconnect();
        else if (needsKey(n))
            n.connectWithPsk(password);
        else
            n.connect();
    }
    function toggleBluetooth(): void {
        if (adapter)
            adapter.enabled = !adapter.enabled;
    }
    function connectDevice(d: var): void {
        if (d.pairing)
            d.cancelPair();
        else if (!d.paired)
            d.pair();
        else
            d.connected = !d.connected;
    }
    function refreshWifi(on: bool): void {
        if (wifi)
            wifi.scannerEnabled = on;
    }
    readonly property var rows: {
        const list = [];
        function add(icon, title, value, shortText = "", muted = false) {
            list.push({
                icon,
                title,
                value,
                shortText,
                muted
            });
        }
        if (keyboard)
            add("", Tr.t("common.layout"), keyboard, layoutLabel(keyboard));
        for (const device of networks) {
            if (device.type === DeviceType.Wifi) {
                const access = device.networks.values.find(n => n.connected);
                add("wifi", "Wi-Fi", access?.name || device.name);
            } else if (device.type === DeviceType.Wired)
                add("wired", "Ethernet", device.name);
        }
        if (!networks.length && Networking.backend !== NetworkBackendType.None)
            add("offline", Tr.t("common.network"), Tr.t("common.offline"), "", true);
        if (adapter) {
            const names = (devices?.values ?? []).filter(d => d.connected).map(d => d.name);
            add("bluetooth", "Bluetooth", adapter.enabled ? names.join(", ") || Tr.t("common.enabledMasculine") : Tr.t("common.offMasculine"), "", !adapter.enabled);
        }
        const casts = notices.link.desktop?.active_casts ?? 0;
        if (casts > 0)
            add("monitor", Tr.t("statusService.captureScreen"), Tr.t("statusService.activeStreams") + casts);
        if (media.inputAvailable)
            add("mic", Tr.t("common.microphone"), media.inputMuted ? Tr.t("common.offMasculine") : Tr.t("common.enabledMasculine"), "", media.inputMuted);
        if (media.available)
            add("sound", Tr.t("common.sound"), media.muted ? Tr.t("common.offMasculine") : Math.round(media.volume * 100) + " %", "", media.muted);
        if (present)
            add(charging ? "charge" : "battery", Tr.t("common.battery"), percent + " %" + (charging ? Tr.t("common.charging") : ""), percent + "%");
        if (notices.link.unread)
            add("bell", Tr.t("common.notifications"), Tr.t("statusService.exists"));
        if (notices.own ? notices.quiet : inhibited === true)
            add("quiet", Tr.t("common.doNotDisturb"), Tr.t("common.enabledMasculine"));
        return list;
    }
}
