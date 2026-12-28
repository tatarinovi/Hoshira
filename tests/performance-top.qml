pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "services"
import "modules"

ShellRoot {
    Window {
        id: window
        width: 380
        height: 640
        visible: true
        PerformancePage {
            id: page
            link: CoreLink {}
            width: parent.width
        }
        Timer {
            running: true
            interval: 350
            onTriggered: {
                try { test.check(); }
                catch (e) { console.error(e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function check() {
                const section = () => findChild(page, "processList");
                const name = () => findChild(page, "processName0")?.text;
                const value = () => findChild(page, "processValue0")?.text;
                const toggle = findChild(page, "toggleTop");
                verify(!section());
                mouseClick(findChild(page, "metricPlot"));
                tryVerify(() => name() === "<CPU>");
                verify(value().endsWith(" %"));
                wait(3250);
                page.metric = "ram";
                tryVerify(() => name() === "Memory");
                verify(value().endsWith(" МиБ"));
                page.metric = "cpu";
                wait(90);
                page.metric = "ram";
                tryVerify(() => name() === "Memory");
                page.metric = "gpu";
                tryVerify(() => !section());
                verify(!toggle.visible);
                page.metric = "cpu";
                verify(toggle.visible && !section());
                wait(3200);
                console.log("TOP_PROCESSES_PASS");
            }
        }
    }
}
