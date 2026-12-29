"""Тестовая служба MPRIS без воспроизведения. Только для частной шины tests/ui.sh."""
import os
import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

if not os.environ["HOME"].startswith("/tmp/hoshira-ui."):
    raise SystemExit(2)
DBusGMainLoop(set_as_default=True)
BASE = "org.mpris.MediaPlayer2"
PLAYER = BASE + ".Player"
PROPS = "org.freedesktop.DBus.Properties"


class TestPlayer(dbus.service.Object):
    status = "Playing"
    track = 1

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        if interface == BASE:
            return {"Identity": "Hoshira Test", "CanQuit": False, "CanRaise": False}
        return {
            "Metadata": dbus.Dictionary({
                "xesam:asText": "[00:00.00]Строка 1\n[00:30.00]Строка 2" if self.track == 2 else "Без таймкодов",
                "xesam:title": f"Трек {self.track}",
                "xesam:artist": dbus.Array(["Hoshira Test"], signature="s"),
                "mpris:trackid": dbus.ObjectPath(f"/track/{self.track}"),
                "mpris:length": dbus.Int64(180000000),
            }, signature="sv"),
            "PlaybackStatus": self.status,
            "Position": dbus.Int64(45000000),
            "CanControl": True, "CanPlay": True, "CanPause": True,
            "CanGoNext": True, "CanGoPrevious": True, "CanSeek": False,
            "Rate": 1.0, "Volume": 1.0,
        }

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, interface, key):
        return self.GetAll(interface)[key]

    @dbus.service.signal(PROPS, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changes, invalidated):
        pass

    def update(self):
        self.PropertiesChanged(PLAYER, self.GetAll(PLAYER), [])
        print(self.status, self.track, flush=True)

    @dbus.service.method(PLAYER)
    def PlayPause(self):
        self.status = "Paused" if self.status == "Playing" else "Playing"
        self.update()

    @dbus.service.method(PLAYER)
    def Play(self):
        self.status = "Playing"
        self.update()

    @dbus.service.method(PLAYER)
    def Pause(self):
        self.status = "Paused"
        self.update()

    @dbus.service.method(PLAYER)
    def Next(self):
        self.track += 1
        self.update()

    @dbus.service.method(PLAYER)
    def Previous(self):
        self.track = max(1, self.track - 1)
        self.update()


bus = dbus.SessionBus()
player = TestPlayer(bus, "/org/mpris/MediaPlayer2")
name = dbus.service.BusName(BASE + ".HoshiraTest", bus=bus)
GLib.MainLoop().run()
