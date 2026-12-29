import QtQuick
import QtTest
import Quickshell
import "KeyboardLayouts.js" as Layouts

ShellRoot {
    CoreLink { id: core }
    KeepAwake { id: awake }
    IdleService { id: idle; link: core; awake: awake; secured: false }
    NaomiPerch { id: perch; link: core; enabled: true }
    NaomiPerch { id: standalone; enabled: true }
    Timer { interval: 80; running: true; onTriggered: test.runChecks() }
    TestCase {
        id: test
        when: false
        function runChecks() {
            verify(standalone.umbriel && perch.umbriel);
            const output = Quickshell.screens[0].name;
            const box = {x:-10, y:60, width:480, height:320, fullscreen:false};
            const scene = {workspaces:[{focused:true,output}], perches:{[output]:box}};
            core.desktop = scene;
            compare(perch.windowRect, Qt.rect(-10,60,480,320));
            core.desktop = Object.assign({},scene,{overview:true});
            compare(perch.windowRect.width,0);
            core.desktop = Object.assign({},scene,{perches:{[output]:Object.assign({},box,{fullscreen:true})}});
            verify(perch.fullscreen && !perch.windowRect.width);
            core.desktop = null;
            verify(!perch.fullscreen && !perch.windowRect.width);

            const keyboard = {keyboard_layouts:["a","b","c"],keyboard_index:2};
            core.desktop = keyboard;
            Layouts.choose(core,1);
            compare(core.sent.length,0);
            Layouts.choose(core,Layouts.nextIndex(core.desktop));
            compare(core.sent.pop(),{v:1,op:"switch_layout",index:0});
            compare(core.desktop.keyboard_index,2);
            core.desktop = Object.assign({},keyboard,{keyboard_can_set:true});
            Layouts.choose(core,1);
            compare(core.sent.pop(),{v:1,op:"switch_layout",index:1});
            core.desktop = Object.assign({},keyboard,{keyboard_index:3});
            Layouts.choose(core,1);
            compare(core.sent.length,0);

            idle.screenMonitor.isIdle = true;
            tryCompare(idle,"pendingOff",true);
            compare(core.sent.pop(),{v:1,op:"power_monitors",on:false});
            idle.screenMonitor.isIdle = false;
            idle.reconcile();
            compare(core.sent.length,0);
            core.monitorPowerResult(false);
            tryCompare(idle,"pendingOff",false);
            compare(core.sent.pop(),{v:1,op:"power_monitors",on:true});
            core.monitorPowerResult(null);
            verify(!!core.idleIssue);
            idle.reconcile();
            compare(core.sent.length,0);
            core.ready = false;
            core.ready = true;
            tryCompare(idle,"pendingOff",false);
            compare(core.sent.pop().on,true);
            core.monitorPowerResult(true);
            verify(!core.idleIssue && !idle.screenOff);
            idle.screenMonitor.isIdle = true;
            tryCompare(idle,"pendingOff",true);
            compare(core.sent.pop().on,false);
            core.ready = false;
            idle.screenMonitor.isIdle = false;
            core.ready = true;
            tryCompare(idle,"pendingOff",false);
            compare(core.sent.pop().on,true);
            core.monitorPowerResult(true);
            compare(core.sent.length,0);
            console.log("UMBRIEL_UI_PASS");
            Qt.quit();
        }
    }
}
