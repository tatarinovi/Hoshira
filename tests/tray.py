"""Два StatusNotifierItem в частной сессии tests/ui.sh."""
import os
import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

if not os.environ["HOME"].startswith("/tmp/hoshira-ui."):
    raise SystemExit(2)
DBusGMainLoop(set_as_default=True)
WATCHER = "org.kde.StatusNotifierWatcher"
ITEM = "org.kde.StatusNotifierItem"


class Tray(dbus.service.Object):
    def __init__(self, bus, path, status):
        self.status = status
        super().__init__(bus, path)
        self.path = path

    @dbus.service.method("com.canonical.dbusmenu", in_signature="iias", out_signature="u(ia{sv}av)")
    def GetLayout(self, parent, depth, names):
        print("menu requested", flush=True)
        child = dbus.Struct((1, dbus.Dictionary({"label": "Hoshira Test"}, signature="sv"), dbus.Array([], signature="v")), signature="ia{sv}av")
        return 1, (0, {"children-display": "submenu"}, [child])

    @dbus.service.method("com.canonical.dbusmenu", in_signature="i", out_signature="b")
    def AboutToShow(self, item):
        print("menu opened", flush=True)
        return False

    @dbus.service.method("com.canonical.dbusmenu", in_signature="isvu")
    def Event(self, item, event, data, timestamp):
        print("event", event, flush=True)

    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return {"Id": self.status, "Title": self.status, "Status": self.status,
                "AttentionIconName": "firefox", "IconName": "btop" if self.status == "Passive" else "firefox",
                "Menu": dbus.ObjectPath(self.path), "Category": "ApplicationStatus", "ItemIsMenu": False}

    @dbus.service.method(ITEM, in_signature="ii")
    def Activate(self, x, y):
        print("activated", flush=True)

    @dbus.service.method(ITEM, in_signature="ii")
    def SecondaryActivate(self, x, y):
        print("secondary", flush=True)

    @dbus.service.method(ITEM, in_signature="is")
    def Scroll(self, amount, direction):
        print("scroll", amount, direction, flush=True)


items = []
for status in ["NeedsAttention", "Passive"]:
    bus = dbus.SessionBus(private=True)
    watcher = dbus.Interface(bus.get_object(WATCHER, "/StatusNotifierWatcher"), WATCHER)
    items.append(Tray(bus, "/StatusNotifierItem", status))
    watcher.RegisterStatusNotifierItem("/StatusNotifierItem")
GLib.MainLoop().run()
