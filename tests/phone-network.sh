#!/bin/bash
set -euo pipefail
qs=$(command -v quickshell)
d=$(mktemp -d /tmp/phoneqa.run.XXXXXXXX)
trap 'rm -rf -- "$d"' EXIT
mkdir "$d/bin" "$d/settings"
cp -r ui/design ui/i18n "$d/"
mkdir "$d/assets"; cp -r ui/assets/fonts "$d/assets/"
cp ui/settings/{PageText,SettingsGroup,PhoneNetwork}.qml "$d/settings/"
cat >"$d/bin/systemctl" <<'FAKE'
#!/bin/sh
echo "$*" >> "$HOME/calls"
case "$*" in
"--user is-active hoshira-connect.service")
   if [ -f "$HOME/on" ]; then echo active; else echo inactive; exit 3; fi;;
"--user start hoshira-connect.service") : >"$HOME/on";;
"--user stop hoshira-connect.service") /bin/rm "$HOME/on";;
*) exit 44;;
esac
FAKE
chmod +x "$d/bin/systemctl"
cat >"$d/test.qml" <<'QML'
import QtQuick
import QtTest
import Quickshell
import "settings"
ShellRoot {
 Window {
   visible: true
   width: 550
   height: 380
   PhoneNetwork {
      id: phone
      width: 520
      property int visits: 0
      onDevices: visits++
   }
   TestCase {
     id: checks
     when: false
     Timer { interval: 200; running: true; onTriggered: { try { checks.test_phone() } finally { Qt.quit() } } }
     function test_phone() {
        const sw = findChild(phone, "phoneService")
        const nav = findChild(phone, "phoneDevices")
        tryCompare(phone,"busy",false)
        compare(sw.checkedState,false)
        mouseClick(nav)
        compare(phone.visits,1)
        for (const target of [true,false]) {
            mouseClick(sw)
            wait(50); verify(!sw.enabled)
            tryCompare(phone,"busy",false)
            compare(sw.checkedState,target)
            verify(!phone.failed)
        }
        console.log("PHONE_QA_PASS")
     }
   }
 }
}
QML
timeout 10 env -i LANG=C.UTF-8 HOME="$d" PATH="$d/bin" XDG_RUNTIME_DIR="$d" DBUS_SESSION_BUS_ADDRESS="unix:path=$d/no" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$d/no" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$qs" -p "$d/test.qml" 2>&1 | tee "$d/log"
grep PHONE_QA_PASS "$d/log"
cat "$d/calls"
diff -u <(printf '%s\n' is-active start is-active stop is-active) <(cut -d' ' -f2 "$d/calls")
