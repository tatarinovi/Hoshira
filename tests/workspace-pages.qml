import QtQuick
import QtTest
import Quickshell
import "settings"

ShellRoot {
    Window {
        visible: true
        width: 900
        height: 900
        Workspaces {
            id: board
            width: parent.width
            executable: Quickshell.env("HOSHIRA_CLI")
        }
        Autostart {
            id: apps
            property string selected: ""
            onOpenRule: appId => selected = appId
            visible: false
            width: parent.width
            executable: board.executable
        }
        Timer {
            interval: 180; running: true
            onTriggered: {
                try { test.check(); } catch (e) { console.error(e, e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function button(root, label) {
                if (!root.visible) return null;
                if (root.text === label && root.click) return root;
                for (const child of root.children) {
                    const found = button(child,label);
                    if (found) return found;
                }
                return null;
            }
            function dragTo(handle, dest) {
                const origin = findChild(board,handle);
                const target = findChild(board,"workspaceCard-"+dest);
                verify(!!origin && !!target);
                const end = target.mapToItem(origin, target.width/2, target.height/2);
                mousePress(origin,8,8);
                mouseMove(origin,8,30,30);
                mouseMove(origin,end.x,end.y,35);
                wait(40);
                mouseRelease(origin,end.x,end.y);
            }
            function check() {
                tryVerify(() => board.rows.length === 2 && !board.busy);
                board.edit(-1,"DP-3");
                board.change("name","Тест");
                board.change("icon","code");
                board.change("startup",true);
                button(board,"Сохранить").click();
                tryVerify(() => board.rows.length === 3 && !board.dirty && !board.busy);
                verify(board.rows[2].startup && board.rows[2].icon === "code");
                wait(100);
                dragTo("workspaceHandle-Тест","Связь");
                tryVerify(() => board.rows[1].name === "Тест" && !board.busy);
                compare(board.rows[1].output,"DP-4");
                board.visible = false;
                apps.visible = true;
                tryVerify(() => button(apps,"Добавить").enabled);
                apps.openEntry(0);
                const placement = findChild(apps,"rulePlacement");
                tryVerify(() => placement?.conflict);
                verify(!apps.hasChanges);
                button(apps,"Правила окон").click();
                compare(apps.selected,"test.hoshira");
                button(apps,"Снять назначение").click();
                verify(!placement.conflict && apps.hasChanges);
                button(apps,"Сохранить").click();
                tryVerify(() => !apps.dirty && button(apps,"Добавить").enabled);
                apps.openEntry(-1);
                button(apps,"Своя команда").click();
                apps.change("command","kitty");
                apps.change("delay",3);
                verify(!button(apps,"Код"));
                button(apps,"Сохранить").click();
                tryVerify(() => !apps.dirty);
                console.log("WORKSPACE_PAGES_PASS");
            }
        }
    }
}
