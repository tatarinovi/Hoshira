import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"

ShellRoot {
    CoreLink { id: core }
    Window {
        visible: true
        width: 520
        height: 740
        Diagnostics {
            id: view
            width: parent.width
            link: core
            executable: Quickshell.env("HOME") + "/hoshira"
        }
        Timer { interval: 150; running: true; onTriggered: test.runChecks() }
        TestCase {
            id: test
            when: false
            function runChecks() {
                tryVerify(() => !view.busy && view.services.length === 3);
                compare(view.failures,1);
                compare(view.services[0].state,"failed");
                verify(view.hint(view.services[0]).includes("время ожидания"));
                verify(view.hint(view.services[2]).includes("Необязательная"));
                const button = findChild(view,"refreshDiagnostics");
                verify(!!button);
                mouseClick(button);
                tryVerify(() => !view.busy && !!view.issue);
                verify(view.issue.includes("systemd"));
                compare(view.services.length,0);
                mouseClick(button);
                tryVerify(() => !view.busy && !!view.issue);
                verify(view.issue.includes("отчёт"));
                verify(!view.issue.includes("private"));
                view.executable = "";
                view.refresh();
                verify(view.issue.includes("пути"));
                view.executable = Quickshell.env("HOME") + "/hoshira";
                view.refresh();
                tryVerify(() => !view.busy && view.services.length === 5);
                for (const id of ["shell", "modules", "external"])
                    verify(findChild(view,"diagnostics-" + id).visible);
                verify(view.metrics(view.services[1]).includes("4.0%"));
                verify(view.metrics(view.services[1]).includes("10.0"));
                verify(!findChild(view,"restart-rawline.service").visible);
                const phone = "hoshira-connect.service";
                const music = "yandex-music.service";
                findChild(view,"restart-" + phone).click();
                compare(view.confirming,phone);
                findChild(view,"cancel-" + phone).click();
                compare(view.confirming,"");
                findChild(view,"restart-" + phone).click();
                findChild(view,"confirm-" + phone).click();
                tryVerify(() => !view.busy && view.services[1]?.cpu_percent === 5);
                compare(view.actionIssue,"");
                findChild(view,"restart-" + music).click();
                findChild(view,"confirm-" + music).click();
                tryVerify(() => !view.busy && view.services[1]?.cpu_percent === 6);
                verify(!!view.actionIssue);
                console.log("DIAGNOSTICS_PAGE_PASS");
                Qt.quit();
            }
        }
    }
}
