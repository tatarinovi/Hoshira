"""Минимальные ответы системных служб на изолированной шине tests/ui.sh."""
import os
import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

if not os.environ["HOME"].startswith("/tmp/hoshira-ui.") or os.environ["DBUS_SESSION_BUS_ADDRESS"] != os.environ["DBUS_SYSTEM_BUS_ADDRESS"]:
    raise SystemExit(2)
DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
nm = "org.freedesktop.NetworkManager"
power = "org.freedesktop.UPower"
notif = "org.freedesktop.Notifications"
props = "org.freedesktop.DBus.Properties"
names = [dbus.service.BusName(name, bus=bus) for name in ((nm, power) if os.getenv("HOSHIRA_TEST_INBOX") else (nm, power, "org.bluez", notif))]
wired = "/org/freedesktop/NetworkManager/Devices/1"
battery = "/org/freedesktop/UPower/devices/DisplayDevice"
adapter = "/org/bluez/hci0"
objects = {}


class Device(dbus.service.Object):
    def __init__(self, path, data):
        super().__init__(bus, path)
        self.data = data
        objects[path] = self

    @dbus.service.method(props, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return self.data.get(interface, {})

    @dbus.service.method(props, in_signature="ss", out_signature="v")
    def Get(self, interface, name):
        return self.data[interface][name]


class Manager(Device):
    @dbus.service.method("org.freedesktop.DBus.ObjectManager", out_signature="a{oa{sa{sv}}}")
    def GetManagedObjects(self):
        return {p: d.data for p, d in objects.items() if p.startswith("/org/bluez/" if self == bluez else "/org/freedesktop/NetworkManager")}

    @dbus.service.method(nm, out_signature="ao")
    def GetAllDevices(self):
        return [wired]

    @dbus.service.method(power, out_signature="ao")
    def EnumerateDevices(self):
        return []

    @dbus.service.method(power, out_signature="o")
    def GetDisplayDevice(self):
        return battery


u = dbus.UInt32
bluez = Manager("/", {})
Device(adapter, {"org.bluez.Adapter1": {"Powered": True, "Name": "Test", "Alias": "Test", "Address": "00:00:00:00:00:01"}})
Manager("/org/freedesktop", {})
Manager("/org/freedesktop/NetworkManager", {nm: {"Devices": dbus.Array([wired], signature="o"), "State": u(70), "Connectivity": u(4), "WirelessEnabled": True, "WirelessHardwareEnabled": True, "ConnectivityCheckAvailable": False, "ConnectivityCheckEnabled": False}})
Device(wired, {nm+".Device": {"DeviceType": u(1), "Interface": "eth0", "State": u(100), "Managed": True, "HwAddress": "00:00:00:00:00:02", "Autoconnect": True, "AvailableConnections": dbus.Array([], signature="o"), "ActiveConnection": dbus.ObjectPath("/"), "InterfaceFlags": u(1)},
               nm+".Device.Wired": {"Carrier": True, "Speed": u(1000)}})
Manager("/org/freedesktop/UPower", {power: {"OnBattery": False}})
Device(battery, {power+".Device": {"IsPresent": True, "PowerSupply": True, "Energy": 40.0, "EnergyFull": 55.0, "EnergyRate": 5.0, "TimeToEmpty": dbus.Int64(0), "TimeToFull": dbus.Int64(10800), "Capacity": 99.0, "IconName": "", "NativePath": "BAT0", "Model": "Test", "Percentage": 73.0, "Type": u(2), "State": u(1)}})
Device("/org/freedesktop/Notifications", {notif: {"Inhibited": True}})
print("ready", flush=True)
GLib.MainLoop().run()
