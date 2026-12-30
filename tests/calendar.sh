#!/usr/bin/env bash
# Private core + offscreen shell, fake DAV requests, fake Secret Service.
set -euo pipefail
python="${HOSHIRA_CALENDAR_PYTHON:-$HOME/.local/lib/hoshira/calendar/bin/python}"
[[ -x $python ]] || python=$(command -v python3)
"$python" -IB tests/calendar.py
home=$(mktemp -d /tmp/hoshira-calendar.XXXXXXXX)
cleanup(){
    if [[ -n ${core:-} ]]; then
        kill "$core" 2>/dev/null || true
        wait "$core" || true
    fi
    rm -rf -- "$home"
}
trap cleanup EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
mkdir -m700 "$XDG_RUNTIME_DIR" "$home/bin"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET XDG_SESSION_DESKTOP XDG_CURRENT_DESKTOP SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software PATH="$home/bin:$PATH"
mkdir -p "$home/.local/lib/hoshira/calendar/bin"
printf '#!/bin/bash\nexec %q "$@"\n' "$python" > "$home/.local/lib/hoshira/calendar/bin/python"
chmod +x "$home/.local/lib/hoshira/calendar/bin/python"
cp -a ui "$home/"
cp tests/calendar.qml "$home/ui/test.qml"
cat > "$home/bin/busctl" <<'STUB'
#!/usr/bin/env bash
set -eu
if [[ $* == "--user --no-pager list" ]]; then
    echo "org.kde.secretservicecompat - - - (activatable)"
elif [[ $* == "--user --no-pager call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus StartServiceByName su org.kde.secretservicecompat 0" ]]; then
    touch "$HOME/kde-activated"
else
    exit 1
fi
STUB
chmod +x "$home/bin/busctl"
cat > "$home/bin/secret-tool" <<'STUB'
#!/usr/bin/env bash
set -eu
[[ -e $HOME/kde-activated ]]
if [[ $1 == store ]]; then
    [[ $2 == "--label=Hoshira CalDAV" && $3 == application && $4 == hoshira-calendar && $5 == account ]]
    [[ $(cat) == fixture-password ]]
    printf %s "$6" > "$HOME/key"
elif [[ $1 == lookup ]]; then
    [[ $2 == application && $3 == hoshira-calendar && $4 == account && $5 == "$(cat "$HOME/key")" ]]
    printf %s fixture-password
else
    exit 1
fi
STUB
chmod +x "$home/bin/secret-tool"
# Replace the network function altogether, never connect to a real endpoint.
{
    sed '/^def request(/,$d' ui/services/caldav_worker.py
    cat tests/calendar-fixture.py
    sed -n '/^def same_origin(/,$p' ui/services/caldav_worker.py
} > "$home/ui/services/caldav_worker.py"
bin="${CARGO_TARGET_DIR:-target}/debug/hoshira"
for initial in yes no; do
    rm -f "$home/kde-activated"
    "$bin" core & core=$!
    FIRST=$initial timeout 15 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/$initial.log"
    grep -q CALENDAR_PASS "$home/$initial.log"
    if grep -qE 'ERROR|WARN|fixture-password' "$home/$initial.log"; then exit 1; fi
    if grep -rq fixture-password "$XDG_CONFIG_HOME"; then exit 1; fi
    kill "$core"
    wait "$core" || true
    unset core
done
