import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"

ShellRoot {
    CoreLink {
        id: core
        property int requests: 0
        onLockRequested: requests++
    }
    KeepAwake { id: awakeTimer }
    SystemActions { id: actions; executable: core.executable }
    IdleService { id: idle; link: core; awake: awakeTimer; secured: false }
    Window {
        visible: true
        width: 600
        height: 880
        PowerIdle { id: settings; width: parent.width; link: core }
        Timer { interval: 160; running: true; onTriggered: test.runChecks() }
        TestCase {
            id: test
            when: false
            function runChecks() {
                compare(idle.lockMonitor.enabled, false);
                compare(idle.sleepMonitor.enabled, false);
                compare(idle.screenMonitor.enabled, false);
                core.ready = true;
                core.coreApi = core.requiredApi;
                core.preferences = {idle_lock_minutes:15, idle_sleep_minutes:5, idle_screen_minutes:1};
                compare(idle.lockMonitor.timeout,900);
                compare(idle.screenMonitor.timeout,60);
                compare(idle.sleepMonitor.timeout,300);
                verify(!idle.lockMonitor.respectInhibitors && idle.screenMonitor.respectInhibitors && idle.sleepMonitor.respectInhibitors);
                compare(findChild(settings,"idle_sleep_minutes-input").text,"5");
                awakeTimer.keepScreen = true;
                awakeTimer.until = Date.now() + 60000;
                idle.screenMonitor.isIdle = true;
                idle.sleepMonitor.isIdle = true;
                wait(65);
                verify(!idle.screenOff && !idle.sleepSent);
                idle.lockMonitor.isIdle = true;
                tryCompare(core,"requests",1);
                idle.secured = true;
                wait(30);
                verify(!idle.sleepSent);
                awakeTimer.until = 0;
                tryCompare(idle,"screenOff",true);
                tryCompare(idle,"sleepSent",true);
                wait(100);
                idle.lockMonitor.isIdle = idle.sleepMonitor.isIdle = idle.screenMonitor.isIdle = false;
                idle.secured = false;
                tryCompare(idle,"screenOff",false);
                wait(100);

                // The sleep threshold is shorter than the lock threshold.
                idle.sleepMonitor.isIdle = true;
                tryCompare(core,"requests",2);
                verify(!idle.sleepSent);
                idle.secured = true;
                tryCompare(idle,"sleepSent",true);
                wait(100);
                compare(core.requests,2);
                idle.sleepMonitor.isIdle = false;
                idle.secured = false;
                awakeTimer.keepScreen = false;
                awakeTimer.until = Date.now() + 60000;
                idle.screenMonitor.isIdle = true;
                tryCompare(idle,"screenOff",true);
                wait(100);
                idle.screenMonitor.isIdle = false;
                tryCompare(idle,"screenOff",false);
                wait(100);
                idle.sleepMonitor.isIdle = true;
                wait(35);
                idle.sleepMonitor.isIdle = false;
                awakeTimer.until = 0;
                wait(65);
                verify(!idle.sleepSent && !idle.sleepDue);
                compare(core.requests,2);
                verify(!core.idleIssue);
                actions.session("logout");
                tryCompare(actions, "busy", false);
                compare(actions.errorText, "");
                console.log("POWER_IDLE_PASS");
                Qt.quit();
            }
        }
    }
}
