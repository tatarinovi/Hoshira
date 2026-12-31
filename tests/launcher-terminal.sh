#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data XDG_DATA_DIRS=$tmp/data XDG_CACHE_HOME=$tmp/cache
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset INVOCATION_ID TERMINAL WAYLAND_DISPLAY DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
mkdir -p "$tmp/data/applications" "$tmp/bin" "$tmp/work"
cp ui/services/LauncherService.qml "$tmp/"
cat > "$tmp/CoreLink.qml" <<'QML'
import QtQuick
QtObject {
    property bool ready: false
    property var preferences: ({})
    signal usageChanged()
    signal ranked(var message)
}
QML
cat > "$tmp/bin/kitty" <<'SH'
#!/bin/sh
printf '%s\n' "$PWD" "$@" > "$HOME/args"
SH
chmod +x "$tmp/bin/kitty"
export PATH=$tmp/bin:$PATH
cat > "$tmp/data/applications/probe.desktop" <<DESKTOP
[Desktop Entry]
Name=Probe
Exec=/usr/bin/true "two words" --flag
Path=$tmp/work
Terminal=true
Type=Application
DESKTOP
cat > "$tmp/test.qml" <<'QML'
import QtQuick
import Quickshell
ShellRoot {
    LauncherService { id: launcher; layouts: ({}); link: CoreLink {} }
    readonly property var apps: DesktopEntries.applications.values
    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            const entry = DesktopEntries.applications.values.find(a => a.name === "Probe");
            if (!entry) return;
            stop();
            launcher.launch({entry:entry});
            finish.start();
        }
    }
    Timer { id: finish; interval: 300; onTriggered: Qt.quit() }
}
QML
timeout 6 quickshell -p "$tmp/test.qml"
printf '%s\n' "$tmp/work" -e /usr/bin/true "two words" --flag | diff - "$tmp/args"
echo LAUNCHER_TERMINAL_PASS
# Exercise both managed launch paths without contacting the session manager.
cat > "$tmp/bin/systemd-run" <<'SH'
#!/bin/sh
[ "$1 $2 $3 $4 $5 $6" = "--user --scope --collect --quiet --expand-environment=no --" ] || exit 1
shift 6
printf '%s\n' "$1" >> "$HOME/scopes"
exec "$@"
SH
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/systemctl"
printf '#!/bin/sh\nprintf "%%s" "$1" > "$HOME/desktop"\n' > "$tmp/bin/gtk-launch"
chmod +x "$tmp/bin/"*
export INVOCATION_ID=fixture
sed -i 's/if (!entry) return;/if (!entry || !launcher.gtkLaunch) return;/' "$tmp/test.qml"
timeout 6 quickshell -p "$tmp/test.qml"
sed -i 's/Terminal=true/Terminal=false/' "$tmp/data/applications/probe.desktop"
timeout 6 quickshell -p "$tmp/test.qml"
printf '%s\n' kitty gtk-launch | diff - "$tmp/scopes"
[[ $(cat "$tmp/desktop") == probe.desktop ]]
echo LAUNCHER_SCOPE_PASS
