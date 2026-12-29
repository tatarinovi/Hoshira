"""Private mock authority. Never send BeginAuthentication to a native helper."""
import os
import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

if not os.environ['HOME'].startswith('/tmp/hoshira-polkit.') or os.environ['DBUS_SYSTEM_BUS_ADDRESS'] != os.environ['DBUS_SESSION_BUS_ADDRESS']:
    raise SystemExit(2)
DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
name = dbus.service.BusName('org.freedesktop.PolicyKit1', bus=bus)
api = 'org.freedesktop.PolicyKit1.Authority'


class Authority(dbus.service.Object):
    @dbus.service.method('org.freedesktop.DBus.Properties', in_signature='s', out_signature='a{sv}')
    def GetAll(self, interface):
        return {'BackendName': 'test', 'BackendVersion': '1', 'BackendFeatures': dbus.UInt32(0)}

    @dbus.service.method(api, in_signature='(sa{sv})ss', out_signature='')
    def RegisterAuthenticationAgent(self, subject, locale, path):
        assert path == '/org/hoshira/PolkitAgent'
        print('register', flush=True)
        if os.path.exists(os.environ['HOME'] + '/busy'):
            raise dbus.DBusException('Busy', name='org.freedesktop.PolicyKit1.Error.Failed')

    @dbus.service.method(api, in_signature='(sa{sv})ssa{sv}', out_signature='')
    def RegisterAuthenticationAgentWithOptions(self, subject, locale, path, options):
        self.RegisterAuthenticationAgent(subject, locale, path)

    @dbus.service.method(api, in_signature='(sa{sv})s', out_signature='')
    def UnregisterAuthenticationAgent(self, subject, path):
        print('unregister', flush=True)


authority = Authority(bus, '/org/freedesktop/PolicyKit1/Authority')
print('ready', flush=True)
GLib.MainLoop().run()
