import QtQuick
import QtTest
import Quickshell
import "settings"

ShellRoot {
    Window {
        visible: true
        width: 900
        height: 900
        Shortcuts {
            id: board
            property string selected: ""
            onOpenRule: appId => selected = appId
            width: parent.width
            executable: Quickshell.env("HOSHIRA_CLI")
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
            function check() {
                const editor = () => findChild(board,"shortcutEditor");
                const chord = () => findChild(board,"shortcutChord");
                tryVerify(() => board.entries.length === 3);
                board.edit("Mod+WheelScrollDown");
                tryVerify(() => !!editor());
                compare(editor().command,"focus-workspace-down");
                chord().text = "Super+W";
                verify(!button(board,"Сохранить").enabled);
                chord().text = "Super+Shift+WheelScrollDown";
                button(board,"Сохранить").click();
                tryVerify(() => !board.editing);
                wait(100);
                button(board,"Программа").click();
                tryVerify(() => editor()?.results.some(a => a.id === "test.hoshira"));
                editor().choose(editor().results.find(a => a.id === "test.hoshira"));
                const placement = () => findChild(board,"rulePlacement");
                tryVerify(() => placement()?.desk === "Код");
                verify(!button(board,"Код"));
                chord().text = "Super+T";
                button(board,"Сохранить").click();
                tryVerify(() => board.entries.length === 4 && !board.editing);
                board.edit("Mod+T");
                tryVerify(() => editor()?.workspace === "");
                compare(editor().appId,"test.hoshira");
                verify(editor().reuse);
                verify(!board.hasChanges);
                button(board,"Правила окон").click();
                compare(board.selected,"test.hoshira");
                button(board,"Отмена").click();
                wait(100);
                board.edit("Mod+M");
                tryVerify(() => placement()?.conflict);
                verify(!board.hasChanges && editor().command.includes("--workspace"));
                button(board,"Снять назначение").click();
                verify(board.hasChanges && !editor().command.includes("--workspace"));
                button(board,"Команда").click();
                verify(!editor().command.includes("--workspace"));
                button(board,"Сохранить").click();
                tryVerify(() => !board.editing);
                console.log("EDITOR_PASS");
            }
        }
    }
}
