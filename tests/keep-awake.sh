#!/usr/bin/env bash
# Private bus only. Never ask the host logind to change the user's session.
set -euo pipefail
if [[ ${1:-} != --private ]]; then
    tmp=$(mktemp -d /tmp/hoshira-awake.XXXXXXXX)
    trap 'rm -rf -- "$tmp"' EXIT
    export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
    export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
    export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
    cp -a ui "$tmp/"
    cp tests/keep-awake.qml "$tmp/ui/test.qml"
    exec_script=$(realpath "$0")
    dbus-run-session -- bash "$exec_script" --private
    exit
fi
export DBUS_SYSTEM_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:?}"
python3 -u - > "$HOME/events" <<'PY' &
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
import dbus, dbus.service, os
DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
name = dbus.service.BusName("org.freedesktop.login1", bus)
class Manager(dbus.service.Object):
    attempt = 0
    @dbus.service.method("org.freedesktop.login1.Manager", in_signature="ssss", out_signature="h")
    def Inhibit(self, what, who, why, mode):
        assert (what, who, mode) == ("sleep", "Hoshira", "block")
        self.attempt += 1
        if self.attempt > 1:
            print('denied')
            raise dbus.DBusException("denied")
        r,w = os.pipe()
        GLib.io_add_watch(r,GLib.IO_HUP,lambda *_: print('released'))
        fd = dbus.types.UnixFd(w)
        os.close(w)
        print('acquired')
        return fd
manager = Manager(bus, "/org/freedesktop/login1")
print('ready')
GLib.MainLoop().run()
PY
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for _ in {1..100}; do grep -q ready "$HOME/events" && break; sleep .02; done
grep -q ready "$HOME/events"
timeout 9 quickshell -p "$HOME/ui/test.qml" 2>&1 | tee "$HOME/log"
grep -q AWAKE_PASS "$HOME/log"
grep -q released "$HOME/events"
grep -q denied "$HOME/events"
! grep -Eq 'TypeError|ReferenceError|Binding loop|Unable to assign|ERROR' "$HOME/log"
