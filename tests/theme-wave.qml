pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "settings"
import "design"

ShellRoot {
    Window {
        id: win
        width: 600
        height: 250
        visible: true
        property int requests: 0
        property bool confirm: true
        Rectangle {
            id: surface
            anchors.fill: parent
            color: Tokens.light ? "white" : "black"
            ActionButton {
                id: button
                x: 40; y: 40; width: 100
                text: "Theme"
                onClicked: wave.change(this, {theme:Tokens.light ? "dark" : "light"})
            }
        }
        ThemeWave {
            id: wave
            contentSurface: surface
            onApply: patch => {
                win.requests++;
                if (win.confirm) Tokens.prefs = Object.assign({}, Tokens.prefs, patch);
            }
        }
        Timer {
            interval: 350
            running: true
            onTriggered: {
                try { test.check(); }
                catch (e) { console.error(e.message, e.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function check() {
                Tokens.prefs = {theme:"dark", motion:150};
                verify(wave.animated);
                verify(!wave.active && !wave.item);
                mouseClick(button, 12, 15);
                tryVerify(() => Tokens.light);
                verify(wave.active);
                compare(Math.round(wave.origin.x), 52);
                compare(Math.round(wave.origin.y), 55);
                tryVerify(() => wave.item && wave.item.radius > 150);
                const frame = grabImage(win.contentItem);
                verify(frame.red(60,140) > 230);
                verify(frame.red(550,190) < 15);
                tryVerify(() => !wave.active && !wave.item);
                compare(grabImage(win.contentItem).red(550,190), 255);
                wave.change(button, {theme:"light"});
                compare(win.requests, 2);
                verify(!wave.active);
                button.forceActiveFocus(Qt.TabFocusReason);
                keyClick(Qt.Key_Space);
                tryVerify(() => !Tokens.light);
                compare(wave.origin.x, 90);
                Tokens.prefs = {theme:"dark", motion:0};
                verify(!wave.active);
                button.click();
                verify(!wave.active && Tokens.light);
                Tokens.prefs = {theme:"light"};
                win.confirm = false;
                button.click();
                tryCompare(win, "requests", 5);
                tryVerify(() => !wave.active && !wave.item);
                verify(Tokens.light);
                win.confirm = true;
                // Reverse an in-flight transition and ensure it owns a fresh layer.
                button.click();
                tryVerify(() => !Tokens.light && wave.active);
                button.click();
                tryVerify(() => Tokens.light && wave.active);
                compare(win.requests, 7);
                wave.visible = false;
                verify(!wave.active && !wave.item);
                wave.visible = true;
                // Immediate navigation must never swallow a pending Core command.
                button.click();
                wave.cancel();
                compare(win.requests, 8);
                verify(!wave.active && !wave.item && !Tokens.light);
                wait(200);
                compare(win.requests, 8);
                console.log("THEME_WAVE_PASS");
                Qt.quit();
            }
        }
    }
}
