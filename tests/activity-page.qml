import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"
import "settings/Navigation.js" as Nav

ShellRoot {
    Window {
        visible: true
        width: 720
        height: 980
        ActivityPage {
            id: view
            width: parent.width
            link: CoreLink {}
        }
        Timer {
            interval: 180
            running: true
            onTriggered: {
                try { test.check(); } catch (e) { console.error(e, e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function check() {
                compare(Nav.find("статистика",false)[0][0],Nav.activity);
                tryVerify(() => view.loaded && !view.busy);
                compare(view.report.total,3610);
                compare(view.report.rows[0].app,"kitty");
                compare(view.duration(3660),"1 ч 1 мин");
                view.period = 7;
                compare(view.report.rows[0].app,"browser");
                compare(view.report.total,7210);
                view.period = 30;
                compare(view.report.total,7241);
                compare(view.report.bars.length,30);
                const button = findChild(view,"clearActivity");
                button.click();
                verify(view.confirming);
                compare(view.report.total,7241);
                button.click();
                tryVerify(() => !view.busy && !view.report.total);
                verify(!view.issue);
                console.log("ACTIVITY_PAGE_PASS");
            }
        }
    }
}
