import QtQuick
import QtTest
import Quickshell
import "settings"
import "services"

ShellRoot {
    Window {
        visible: true
        width: 900
        height: 1100
        color: "#222526"
        WindowRules {
            id: board
            width: parent.width
            link: CoreLink {}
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
            function moveFirst() {
                wait(100);
                const handle = findChild(board,"ruleHandle-0");
                verify(!!handle);
                mousePress(handle,6,12);
                mouseMove(handle,6,84,40);
                mouseRelease(handle,6,84);
            }
            function check() {
                board.openApp("test.sorae");
                tryVerify(() => board.indexEditing === 0 && board.spaces.length === 2);
                compare(board.values.workspace,"Связь");
                button(board,"Отмена").click();
                button(board,"Диалог").click();
                verify(!button(board,"Сохранить").enabled);
                button(board,"Открытые").click();
                tryVerify(() => !!button(board,"Test [123]"));
                button(board,"Test [123]").click();
                compare(board.values.app,"^test\\.new$");
                compare(board.values.title,"");
                button(board,"Код").click();
                button(board,"Предпросмотр").click();
                compare(board.values.width,520);
                button(board,"Сохранить").click();
                tryVerify(() => board.rows.length === 2 && !board.dirty);
                board.openApp("test.new");
                compare(board.indexEditing,1);
                compare(board.values.workspace,"Код");
                verify(board.values.floating);
                moveFirst();
                tryVerify(() => board.rows[0].workspace === "Код");
                moveFirst();
                tryVerify(() => board.rows[0].workspace === "Связь");
                console.log("RULES_PASS");
            }
        }
    }
}
