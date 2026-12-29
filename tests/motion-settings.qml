import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"
import "design"
import "design/Motion.js" as Motion

ShellRoot {
    CoreLink { id: core }
    ConfigObserver { id: other }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    Window {
        visible: true
        width: 660
        height: 950
        Flickable {
            anchors.fill: parent
            contentHeight: page.implicitHeight
            MotionPage {
                id: page
                width: parent.width
                link: core
                executable: Quickshell.env("MOTION_BIN")
            }
        }
        Timer {
            interval: 100
            running: true
            onTriggered: {
                try { test.exercise(); }
                catch (e) { console.error(e.message, e.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function exercise() {
                const editor = findChild(page, "compositor-motion");
                tryVerify(() => core.ready && other.ready && editor.saved.revision && !editor.busy);
                verify(page.enabled);
                for (const group of Motion.groups) {
                    for (const item of group.items) compare(Tokens[item.key], item.ms);
                    const key = group.items[0].key;
                    findChild(page, "expand-" + key).click();
                    findChild(page, "disable-" + key).click();
                    tryVerify(() => group.items.every(item => Tokens[item.key] === 0));
                    findChild(page, "reset-" + key).click();
                    tryVerify(() => group.items.every(item => Tokens[item.key] === item.ms));
                }
                const input = findChild(page, "menuReveal-input");
                input.text = "240";
                input.submit();
                tryCompare(Tokens, "menuReveal", 240);
                findChild(page, "preset-65").click();
                tryCompare(Tokens, "menuReveal", 156);
                Tokens.gamePauseMotion = true;
                compare(Tokens.menuReveal, 0);
                Tokens.gamePauseMotion = false;
                compare(Tokens.menuReveal, 156);
                findChild(page, "preset-0").click();
                tryCompare(Tokens, "menuReveal", 0);
                tryVerify(() => other.preferences.motion_durations?.menuReveal === 240);
                findChild(page, "reset-shell-motion").click();
                tryCompare(Tokens, "menuReveal", 180);
                tryVerify(() => !other.preferences.motion_durations);
                findChild(editor, "compositor-group-0").click();
                findChild(editor, "compositor-group-1").click();
                findChild(editor, "slowdown").edited(0.8);
                verify(page.dirty);
                findChild(editor, "slowdown").edited(1);
                verify(!page.dirty);
                findChild(editor, "window-open-value").edited(310);
                findChild(editor, "window-resize-damping").edited(0.8);
                findChild(editor, "overview-open-close").edited(false);
                verify(page.dirty);
                const old = editor.saved.revision;
                findChild(editor, "apply-motion").click();
                tryVerify(() => !editor.busy && (!page.dirty || !!editor.issue));
                compare(editor.issue, "");
                verify(!page.dirty && old !== editor.saved.revision);
                compare(findChild(editor, "window-open-value").current, 310);
                compare(findChild(editor, "window-resize-damping").current, 0.8);
                compare(findChild(editor, "overview-open-close").current, false);
                console.log("MOTION_PASS");
                Qt.quit();
            }
        }
    }
}
