import QtQuick
import Quickshell
import QtTest
import "design"
import "settings"

ShellRoot {
    Window {
        visible: true
        width: 270
        height: 190
        Rectangle {
            id: area
            anchors.fill: parent
            color: Tokens.panel
            ActionButton {
                id: button
                x: 20; y: 20
                text: "Test"
                width: 180
            }
            NavItem {
                id: nav
                x: 20; y: 80
                text: "Test"
                width: 180
                selected: false
                iconPath: "network"
            }
        }
        Timer { interval: 150; running: true; onTriggered: { try { test.exercise(); } catch (e) { console.error(e.stack); Qt.exit(1); } } }
        TestCase {
            id: test
            when: false
            function sameShade(actual, expected) {
                // Allow 16-bit colour rounding after unpremultiplication.
                for (const channel of ["a", "r", "g", "b"])
                    verify(Math.abs(actual[channel] - expected[channel]) < 0.001);
            }
            function inspect(item, hover) {
                const read = () => {
                    const shot = grabImage(area);
                    const x = item.x + item.width - 15, y = item.y + item.height/2;
                    return [shot.red(x,y), shot.green(x,y), shot.blue(x,y)];
                };
                const frames = [read()];
                if (hover) mouseMove(item, 20, 14);
                else mouseMove(area, 260, 180);
                for (let n=0; n<16; ++n) {
                    wait(18);
                    frames.push(read());
                }
                compare(item.hovered, hover);
                sameShade(item.background.color, hover ? Tokens.hover : item === button ? Tokens.surface : Qt.rgba(0,0,0,0));
                for (let c = 0; c < 3; ++c) {
                    const first = frames[0][c], last = frames[frames.length-1][c];
                    const direction = last >= first ? 1 : -1;
                    let best = direction * first;
                    for (const frame of frames) {
                        const value = direction * frame[c];
                        verify(value >= best - 2, "Hover reversed in channel " + c + ": " + JSON.stringify(frames));
                        best = Math.max(best, value);
                    }
                }
            }
            function exercise() {
                for (const theme of ["dark","light"]) {
                    Tokens.prefs = {theme, motion:200};
                    wait(300);
                    for (const item of [button,nav]) {
                        inspect(item,true);
                        inspect(item,false);
                    }
                }
                // Reverse the animation twice before it settles.
                mouseMove(button, 20, 14);
                wait(65);
                mouseMove(area, 260, 180);
                wait(50);
                mouseMove(button, 20, 14);
                wait(300);
                sameShade(button.background.color, Tokens.hover);
                Tokens.prefs = {motion: 0};
                button.selected = true;
                wait(20);
                sameShade(button.background.color, Tokens.panelSelection);
                mouseMove(area, 260, 180);
                wait(20);
                sameShade(button.background.color, Tokens.panelSelection);
                console.log("HOVER_PASS");
                Qt.quit();
            }
        }
    }
}
