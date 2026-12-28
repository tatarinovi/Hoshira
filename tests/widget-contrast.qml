import QtQuick
import Quickshell
import QtTest
import "services"
import "design"
import "modules/desktop"

ShellRoot {
    CoreLink { id: core }
    ClockSource { id: clockSource; showSeconds: true }
    Window {
        visible: true
        width: 1000
        height: 720
        Image { anchors.fill: parent; source: "split.ppm"; smooth: false }
        WallpaperLight {
            source: "split.ppm"
            cropWidth: 1
            cropHeight: 1
            onSampled: grid => core.luminanceMaps = {"TEST":grid}
        }
        WidgetEditor {
            id: editor
            anchors.fill: parent
            link: core
            output: "TEST"
            clock: clockSource
            weather: ({})
            media: ({player:null})
        }
        Timer {
            interval: 200
            running: true
            onTriggered: {
                try { test.exercise(); }
                catch (error) { console.error(error.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function exercise() {
                tryVerify(() => core.ready && core.luminanceMaps.TEST?.length === 2304);
                editor.load();
                editor.add("clock");
                editor.change(0, {x:0, y:100, opacity:0});
                const card = findChild(editor, "desktopCard-0");
                const digits = findChild(card, "widgetMain");
                const toggle = findChild(editor, "local_contrast");
                const accent = Tokens.accent;
                verify(!toggle.selected && !card.adaptive);
                wait(150);
                mouseClick(toggle);
                tryVerify(() => card.adaptive && card.wallpaperLuma < 0.05);
                verify(digits.color.r > 0.95);
                compare(card.color.a, 0);
                const origin = card.mapToItem(editor, 64, 60);
                mousePress(editor, origin.x, origin.y);
                mouseMove(editor, origin.x + 620, origin.y, 60);
                tryVerify(() => card.x > 550);
                verify(digits.color.r > 0.95);
                mouseRelease(editor, origin.x + 620, origin.y);
                tryVerify(() => card.wallpaperLuma > 0.95);
                verify(digits.color.r < 0.1);
                editor.change(0, {opacity:70});
                verify(card.color.r > 0.8 && Math.abs(card.color.a - 0.7) < 0.001);
                compare(Tokens.accent, accent);
                editor.save();
                tryVerify(() => core.preferences.widgets?.TEST?.[0]?.local_contrast === true);
                core.luminanceMaps = {};
                tryVerify(() => !card.adaptive);
                compare(String(digits.color), String(Tokens.text));
                console.log("WIDGET_CONTRAST_PASS");
                Qt.quit();
            }
        }
    }
}
