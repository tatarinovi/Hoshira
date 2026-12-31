#!/usr/bin/env bash
# Use the real shell tray in a private D-Bus session with a synthetic VPN menu.
set -euo pipefail
if [[ ${1:-} != isolated ]]; then
    exec dbus-run-session -- bash "$0" isolated
fi
bin=$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")
tmp=$(mktemp -d /tmp/hoshira-ngate.XXXXXXXX)
trap 'for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done; wait || true; rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache XDG_DATA_HOME=$tmp/data
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/missing
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET
lib=$tmp/.local/lib/hoshira
mkdir -p "$lib/ui/services" "$tmp/data/applications"
ln -s "$(command -v quickshell)" "$lib/quickshell"
cp -r ui/i18n "$lib/ui/"
cp ui/services/{NGate,TrayMenuSource}.qml "$lib/ui/services/"
printf 'import Quickshell\nimport "services"\nShellRoot { NGate {} }\n' >"$lib/ui/shell.qml"
printf '[Desktop Entry]\nType=Application\nName=CryptoPro NGate\nExec=/usr/bin/touch %s/launched\n' "$tmp" >"$tmp/data/applications/ngateclient.desktop"
"$lib/quickshell" -p "$lib/ui" >"$tmp/log" 2>&1 &
expect() {
    for i in {1..60}; do
        if "$bin" ngate status 2>/dev/null | grep -q "$1"; then return; fi
        sleep .1
    done
    cat "$tmp/log"
    "$bin" ngate status
    exit 1
}
expect '"available":true'
if "$bin" ngate save </dev/null 2>/dev/null; then exit 1; fi
"$bin" ngate connect
python3 -u - >"$tmp/events" <<'PY' &
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
menu = 'com.canonical.dbusmenu'
class Client(dbus.service.Object):
    revision = 1
    @dbus.service.method('org.freedesktop.DBus.Properties', in_signature='s', out_signature='a{sv}')
    def GetAll(self, interface):
        if interface == menu: return {}
        return {'Id':'NGateClient', 'Title':'NGateClient', 'Status':'Active',
                'Menu':dbus.ObjectPath('/StatusNotifierItem'), 'Category':'ApplicationStatus',
                'IconName':'network-vpn', 'ItemIsMenu':False}
    @dbus.service.method(menu, in_signature='iias', out_signature='u(ia{sv}av)')
    def GetLayout(self, parent, depth, names):
        label = ['_Connect','_Disconnect','_Quit'][self.revision-1]
        row = dbus.Struct((self.revision, dbus.Dictionary({'label':label}, signature='sv'), dbus.Array([],signature='v')),signature='ia{sv}av')
        rows = [row]
        if self.revision == 2:
            rows.append(dbus.Struct((4, dbus.Dictionary({'label':'Mi_nimize'},signature='sv'), dbus.Array([],signature='v')),signature='ia{sv}av'))
        return self.revision,(0,{'children-display':'submenu'},rows)
    @dbus.service.method(menu, in_signature='i', out_signature='b')
    def AboutToShow(self,item):
        return False
    @dbus.service.signal(menu, signature='ui')
    def LayoutUpdated(self, revision, parent):
        pass
    @dbus.service.method(menu, in_signature='isvu')
    def Event(self,item,event,data,stamp):
        if event == 'clicked':
            print(int(item))
            if item == 4: return
            self.revision += 1
            self.LayoutUpdated(self.revision,0)
client = Client(bus,'/StatusNotifierItem')
watcher = bus.get_object('org.kde.StatusNotifierWatcher','/StatusNotifierWatcher')
dbus.Interface(watcher,'org.kde.StatusNotifierWatcher').RegisterStatusNotifierItem('/StatusNotifierItem')
GLib.MainLoop().run()
PY
expect '"active":true'
test -f "$tmp/launched"
for i in {1..30}; do if grep -qx 4 "$tmp/events"; then break; fi; sleep .1; done
"$bin" ngate connect
"$bin" ngate disconnect
expect '"known":false'
if "$bin" ngate disconnect; then exit 1; fi
[[ $(cat "$tmp/events") == $'1\n4\n2' ]]
echo NGATE_TRAY_PASS
