#!/usr/bin/env bash
# Real libnm parser, isolated core and fake NetworkManager transport.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-wg.XXXXXXXX)
cleanup(){
    if [[ -n ${core:-} ]]; then kill "$core" 2>/dev/null || true; wait "$core" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/absent DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/absent
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
mkdir -m700 "$tmp/bin" "$tmp/run" "$tmp/network # 1"
cp -a ui "$tmp/"
cp tests/wireguard.qml "$tmp/ui/test.qml"
cat >"$tmp/network # 1/wg0.conf" <<'CONF'
[Interface]
PrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
Address = 192.0.2.2/32
[Peer]
PublicKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
AllowedIPs = 192.0.2.0/24
CONF
printf '[Interface]\nPrivateKey = REDACTED_TEST_VALUE\n' >"$tmp/bad.conf"
# Replace only the system bus client in the private copy.
sed -i 's/save_profile(NM.Client.new(None), profile)/save_profile(TestClient(), profile)/' "$tmp/ui/services/wireguard_import.py"
cat >"$tmp/client" <<'PY'
class TestClient:
    def get_connections(self):
        return []

    def add_connection_async(self, profile, persistent, cancellable, finish):
        settings = profile.get_setting_connection()
        assert persistent and not settings.props.autoconnect
        assert settings.get_num_permissions() == 1
        self.profile = profile
        GLib.idle_add(finish, self, None)

    def add_connection_finish(self, result):
        with open(os.path.join(os.environ["HOME"], "imported"), "w") as out:
            out.write(self.profile.get_uuid())
        return self.profile
PY
sed -i '/^import sys$/r '"$tmp/client" "$tmp/ui/services/wireguard_import.py"
cat >"$tmp/bin/nmcli" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
[[ "$HOME" == /tmp/hoshira-wg.* && "$LC_ALL" == C ]]
echo "$*" >>"$HOME/requests"
uuid=11111111-2222-3333-4444-555555555555
if [[ $1 == -c ]]; then
    [[ "$*" == "-c no -t -e yes -f UUID,TYPE,STATE,NAME connection show --order name" ]]
    [[ ! -f $HOME/unavailable ]] || exit 8
    echo '00000000-0000-0000-0000-000000000001:802-3-ethernet:activated:LAN'
    echo '00000000-0000-0000-0000-000000000002:tun:activated:Other'
    state=
    if [[ -e $HOME/connected ]]; then state=activated; fi
    printf '%s:wireguard:%s:%s\n' "$uuid" "$state" 'Demo\: Test\\Lab'
    echo '22222222-2222-3333-4444-555555555555:wireguard::Other'
    if [[ -e $HOME/imported ]]; then echo "$(cat "$HOME/imported"):wireguard::wg0"; fi
elif [[ "$*" == "-w 25 connection up uuid $uuid" ]]; then
    touch "$HOME/connected"
elif [[ "$*" == "-w 25 connection down uuid $uuid" ]]; then
    rm "$HOME/connected"
    touch "$HOME/unavailable"
else
    exit 9
fi
STUB
cat >"$tmp/bin/systemctl" <<'STUB'
#!/bin/sh
set -eu
case "$*" in
  "--user show --property=LoadState,ActiveState,UnitFileState rawline.service")
    echo LoadState=loaded
    if test -e "$HOME/off"; then echo ActiveState=inactive; else echo ActiveState=active; fi
    if test -e "$HOME/disabled"; then echo UnitFileState=disabled; else echo UnitFileState=enabled; fi;;
  "--user disable rawline.service") touch "$HOME/disabled";;
  "--user enable rawline.service") rm "$HOME/disabled";;
  "--user stop rawline.service") touch "$HOME/off";;
  "--user start rawline.service") rm "$HOME/off";;
  *) exit 1;;
esac
STUB
chmod +x "$tmp/bin/systemctl"
cat >"$tmp/bin/rawlinectl" <<'STUB'
#!/usr/bin/env bash
set -eu
[[ "$THRONE_KEY_FILE" == "$XDG_CONFIG_HOME/hoshira/throne.key" ]]
[[ "$(stat -c %a "$THRONE_KEY_FILE")" == 600 ]]
[[ "$(cat "$THRONE_KEY_FILE")" == "$(printf 'X%.0s' {1..43})" ]]
[[ "$*" != *XXXXXXXX* && "$*" == *status ]]
test ! -e "$HOME/off" || exit 1
echo '{"state":"idle","tun":false}'
STUB
chmod +x "$tmp/bin/nmcli" "$tmp/bin/rawlinectl"
export PATH="$tmp/bin:$PATH"
"${CARGO_TARGET_DIR:-target}/debug/hoshira" core >"$tmp/core.log" 2>&1 & core=$!
timeout 20 quickshell -p "$tmp/ui/test.qml" 2>&1 |tee "$tmp/out"
grep -q WIREGUARD_PASS "$tmp/out"
[[ $(grep -c 'connection up uuid' "$tmp/requests") == 1 ]]
! grep -E 'XXXXXXXXXX|AAAAAAAAAA|REDACTED_TEST_VALUE|ERROR|WARN scene|TypeError|Binding loop' "$tmp/out" "$tmp/requests" "$tmp/core.log"
