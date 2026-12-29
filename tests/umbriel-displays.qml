import QtQuick
import QtTest
import Quickshell
import "settings"

ShellRoot {
    QtObject {
        id: config
        property bool ready: true
        property bool busy: false
        property bool dirty: false
        property var snapshot: ({local:{output:{"display 1":{mode:"2560x1440@164.836"}}}})
        property var outputs: ({"display 1": {mode:"2560x1440@164.836"}, "HDMI-A-1": {position:[2560,0]}})
        function inherited(path, fallback) { return fallback; }
        function get(path, fallback) {
            return path === "output" ? outputs : outputs[path[1]]?.[path[2]] ?? fallback;
        }
        function has(path) { return get(path, null) !== null; }
        function set(path,value) {
            const item = Object.assign({},outputs[path[1]],{[path[2]]:value});
            outputs = Object.assign({},outputs,{[path[1]]:item});
        }
        function reset(path) { set(path, null); }
    }
    Window {
        id: frame
        visible: true
        width: 864
        height: 980
        color: "#202835"
        UmbrielDisplays {
            id: page
            x: 16
            y: 16
            width: parent.width - 32
            source: config
            link: QtObject {
                property bool ready: true
                property bool needsUpdate: false
                property var preferences: ({primary_output:"DP-1"})
                function setOption(key, value) { preferences = {[key]: value}; }
            }
        }
        Timer {
            interval: 200
            running: true
            onTriggered: {
                try { test.check(); } catch (e) { console.error(e,e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function check() {
                tryVerify(() => page.screens.length === 2);
                compare(page.selected, "DP-1");
                compare(page.validationError,"");
                compare(page.current.key, "display 1");
                compare(page.current.mode.refresh_mhz,164836);
                verify(page.current.adaptive === false);
                config.reset(["output","display 1","mode"]);
                compare(page.current.mode.refresh_mhz,59951);
                config.set(["output","display 1","mode"],"highest_refresh");
                compare(page.current.mode.refresh_mhz,164836);
                const screenshot = Quickshell.env("HOSHIRA_DISPLAY_SHOT");
                if (screenshot) grabImage(frame.contentItem).save(screenshot);
                const right = findChild(page,"screen-HDMI-A-1");
                mousePress(right,40,40,Qt.LeftButton);
                mouseMove(right,80,40);
                mouseRelease(right,40,40,Qt.LeftButton);
                compare(page.selected,"HDMI-A-1");
                verify(page.current.x > 2560);
                findChild(page,"select-DP-1").click();
                const refresh = findChild(page,"Частота");
                refresh.activated(1);
                compare(config.outputs["display 1"].mode,"2560x1440@59.951");
                findChild(page,"Разрешение").activated(1);
                compare(config.outputs["display 1"].mode,"1920x1080@60.000");
                findChild(page,"Масштаб").activated(page.scales.indexOf(1.25));
                compare(page.current.w,1536);
                findChild(page,"Поворот").activated(1);
                compare(page.current.w,864);
                page.arrange(false);
                compare(config.outputs["HDMI-A-1"].position,[864,0]);
                findChild(page,"select-HDMI-A-1").click();
                compare(page.current.mode.refresh_mhz,164999);
                verify(page.current.adaptive === null);
                const x = findChild(page,"position-x");
                x.text = "320";
                x.editingFinished();
                verify(page.validationError.includes("перекрываются"));
                page.arrange(true);
                compare(page.validationError,"");
                compare(x.text,"0");
                page.switchOutput(false);
                compare(page.screens.length,1);
                findChild(page,"select-DP-1").click();
                page.switchOutput(false);
                compare(page.screens.length,1);
                verify(!findChild(page,"useOutput").enabled);
                findChild(page,"select-HDMI-A-1").click();
                page.switchOutput(true);
                compare(page.screens.length,2);
                config.dirty = true;
                page.receive([page.outputs[0]]);
                compare(page.selected,"DP-1");
                compare(page.screens.length,1);
                verify(page.validationError.includes("Состав"));
                config.dirty = false;
                compare(page.validationError,"");
                page.receive([]);
                verify(!!page.validationError);
                console.log("UMBRIEL_DISPLAYS_PASS");
            }
        }
    }
}
