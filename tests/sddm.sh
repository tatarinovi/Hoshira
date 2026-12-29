#!/usr/bin/env bash
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-sddm.XXXXXXXX)
trap 'rm -rf -- "$home"' EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config XDG_CACHE_HOME=$home/cache XDG_DATA_HOME=$home/data
mkdir -m700 "$home/run" "$home/share"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
tools/install-sddm --stage "$home/theme"
cp ui/assets/dusk.png "$home/share/background"
cp ui/assets/dusk.png "$home/share/demo"
cp ui/assets/dusk.png "$home/share/another"
printf 'P6\n2 1\n255\n\x54\x87\x21\x23\x32\x65' > "$home/share/palette.ppm"
sed -i "s|file:///var/lib/hoshira-login/share/|file://$home/share/|;s|file:///var/lib/AccountsService/icons/|file://$home/share/|" "$home/theme/Main.qml"
cp tests/sddm.qml "$home/test.qml"
if [[ -n ${HOSHIRA_SDDM_SIZE:-} ]]; then
    [[ $HOSHIRA_SDDM_SIZE =~ ^([0-9]+)x([0-9]+)$ ]] || exit 2
    sed -i "s/width: 1440; height: 900/width: ${BASH_REMATCH[1]}; height: ${BASH_REMATCH[2]}/" "$home/test.qml"
fi
set +e
export QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="qml.debug=true;qml.warning=true;qml.critical=true"
timeout 12 /usr/lib/qt6/bin/qml "$home/test.qml" -- "${HOSHIRA_SDDM_SHOT:-}" 2>&1 |tee "$home/out"
status=${PIPESTATUS[0]}
set -e
[[ $status == 47 ]] || { echo "Greeter test exited $status"; exit 1; }
echo SDDM_PASS
! grep -E 'Error|Cannot assign|Binding loop|Unable to assign' "$home/out"
