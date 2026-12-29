# Sourced only by tests/ui.sh inside its private session.
export HOSHIRA_MOTION=0 HOSHIRA_PROFILE_GPU=0
for i in {1..500}; do
    printf '[Desktop Entry]\nType=Application\nName=Test application %s\nExec=/usr/bin/true\nIcon=utilities-terminal\n' "$i" >"$HOME/data/applications/app$i.desktop"
done
sed -i '/^    LoginSync {/d;s/city: core.preferences.weather_city ?? ""/city: ""/' "$HOME/probe/shell.qml"
start_core
sed -i '/^    property string output:/a\    property double began: 0
/^    onOutputChanged: {/a\        if (output) began = Date.now();
 /service.ranked = message.rows.map/a\            console.log("RANKED", service.apps.length, Date.now() - service.began);
 /let batch = \[\];/a\        console.log("UPLOAD", apps.length);' "$HOME/probe/services/LauncherService.qml"
log=$HOME/performance.log
quickshell -p "$HOME/probe" >"$log" 2>&1 & ui_pid=$!
until_ok grep -q 'Configuration Loaded' "$log"
sleep 2
bash tools/profile.sh "$ui_pid" 6
ranked() { [[ $(grep -c RANKED "$log") -ge $1 ]]; }
for i in {1..8}; do
    quickshell ipc --pid "$ui_pid" call launcher toggle
    until_ok ranked "$i"
    sleep .35
    quickshell ipc --pid "$ui_pid" call launcher toggle
    sleep .4
done
grep -E 'UPLOAD|RANKED' "$log"
[[ $(grep -c UPLOAD "$log") == 1 && $(grep -c RANKED "$log") == 8 ]]
bash tools/profile.sh "$ui_pid" 2
# A fresh connection must get exactly one new catalogue.
stop "$core"
start_core
reloaded() { [[ $(grep -c UPLOAD "$log") == 2 ]]; }
until_ok reloaded
quickshell ipc --pid "$ui_pid" call launcher toggle
until_ok ranked 9
echo RECONNECT_PASS
stop "$ui_pid"
