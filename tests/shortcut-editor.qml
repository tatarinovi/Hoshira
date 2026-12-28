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
            width: parent.width
            executable: Quickshell.env("SORAE_CLI")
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
                tryVerify(() => board.entries.length === 2);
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
                tryVerify(() => editor()?.results.some(a => a.id === "test.sorae"));
                editor().choose(editor().results.find(a => a.id === "test.sorae"));
                button(board,"Код").click();
                chord().text = "Super+T";
                button(board,"Сохранить").click();
                tryVerify(() => board.entries.length === 3 && !board.editing);
                board.edit("Mod+T");
                tryVerify(() => editor()?.workspace === "Код");
                compare(editor().appId,"test.sorae");
                verify(editor().reuse);
                console.log("EDITOR_PASS");
            }
        }
    }
}
