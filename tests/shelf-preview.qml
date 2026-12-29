import QtQuick
import QtTest
import Quickshell
import "services"
import "modules/island"

ShellRoot {
    FileShelf { id: files }
    Window {
        visible: true
        width: 640
        height: 350
        ShelfPane {
            id: pane
            anchors.fill: parent
            shelf: files
            receiving: false
            executable: Quickshell.env("HOME") + "/reader"
            property int focusedCount: 0
            onRequestFocus: focusedCount++
        }
        Timer {
            running: true
            interval: 160
            onTriggered: {
                try { test.exercise(); }
                catch (e) { console.error(e.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function exercise() {
                verify(!pane.handleKey(Qt.Key_Space));
                const base = "file://" + Quickshell.env("HOME") + "/";
                const sources = ["slow.txt", "текст%20%231.txt", "missing", "frame.png", "clip.mp4"];
                verify(files.add(sources.map(name => base + name)));
                const list = findChild(pane, "shelfList");
                tryVerify(() => !!list.itemAtIndex(0));
                mouseClick(list.itemAtIndex(0), 50, 22);
                compare(pane.focusedCount, 1);
                compare(pane.selectedIndex, 0);
                verify(!pane.previewing);
                verify(pane.handleKey(Qt.Key_Space));
                wait(170);
                verify(pane.handleKey(Qt.Key_Right));
                const preview = findChild(pane, "shelfPreview");
                const body = findChild(pane, "shelfText");
                let stale = false;
                body.textChanged.connect(() => { if (body.text === "Outdated") stale = true; });
                tryCompare(body, "text", "<b>Текст</b>");
                compare(body.textFormat, Text.PlainText);
                verify(!stale);
                verify(pane.handleKey(Qt.Key_Return));
                compare(pane.opened, files.entries[1].uri);
                verify(pane.handleKey(Qt.Key_Down));
                tryVerify(() => !!preview.result?.message);
                if (Quickshell.env("HOSHIRA_TEST_FRAME") === "1") {
                    const image = findChild(pane, "shelfPicture");
                    for (const kind of ["image","video"]) {
                        verify(pane.handleKey(Qt.Key_Right));
                        tryVerify(() => preview.result?.kind === kind && image.status === Image.Ready);
                    }
                }
                verify(pane.handleKey(Qt.Key_Escape));
                verify(!pane.previewing);
                verify(pane.handleKey(Qt.Key_Up));
                const selected = pane.selectedUri;
                files.remove(files.entries[0].uri);
                compare(pane.selectedUri, selected);
                files.sending = true;
                verify(!pane.handleKey(Qt.Key_Space));
                files.sending = false;
                verify(pane.handleKey(Qt.Key_Space));
                files.clear();
                verify(!pane.previewing);
                verify(!pane.handleKey(Qt.Key_Return));
                console.log("SHELF_PREVIEW_PASS");
                Qt.quit();
            }
        }
    }
}
