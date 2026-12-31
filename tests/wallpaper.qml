import QtQuick
import Quickshell
import QtTest
import "design"
import "modules"

ShellRoot {
    Window {
        visible: true
        width: 240
        height: 160
        color: "black"
        Wallpaper {
            id: wallpaper
            anchors.fill: parent
            path: Quickshell.env("HOME") + "/red.ppm"
            radius: 0
        }
        Timer { interval: 100; running: true; onTriggered: { try { test.exercise(); } catch (e) { console.error(e.stack); Qt.exit(1); } } }
        TestCase {
            id: test
            when: false
            function checkFrame(channel) {
                compare(wallpaper.front.opacity, 1);
                compare(wallpaper.nextFrame.opacity, 0);
                // Offscreen Qt may truncate the last step of the dissolve to 254.
                // Check all channels so that a remnant of the previous frame fails.
                const image = grabImage(wallpaper);
                const pixel = [image.red(10, 10), image.green(10, 10), image.blue(10, 10)];
                for (let i = 0; i < 3; i++) {
                    if (i === channel) verify(pixel[i] >= 254);
                    else compare(pixel[i], 0);
                }
            }
            function exercise() {
                const path = name => Quickshell.env("HOME") + "/" + name + ".ppm";
                const showing = name => wallpaper.front.source.toString().endsWith(name + ".ppm");
                Tokens.prefs = {motion: 200};
                tryVerify(() => showing("red"));
                checkFrame(0);
                wallpaper.path = path("blue");
                verify(showing("red"));
                tryVerify(() => wallpaper.transitioning && wallpaper.nextFrame.opacity > 0.18);
                const blended = grabImage(wallpaper);
                const red = blended.red(10, 10), blue = blended.blue(10, 10);
                verify(red > 0 && blue > 0 && red + blue >= 253, "Expected two opaque frames");
                wallpaper.path = path("red");
                wallpaper.path = path("green");
                tryVerify(() => showing("green") && !wallpaper.transitioning);
                checkFrame(1);
                compare(wallpaper.nextFrame.source.toString(), "");
                wallpaper.radius = 40;
                wallpaper.path = path("red");
                tryVerify(() => wallpaper.transitioning);
                Tokens.prefs = {motion: 0};
                tryVerify(() => showing("red") && !wallpaper.transitioning);
                wallpaper.path = path("blue");
                tryVerify(() => showing("blue") && !wallpaper.transitioning);
                wallpaper.radius = 0;
                tryVerify(() => grabImage(wallpaper).blue(10, 10) >= 254);
                checkFrame(2);
                console.log("WALLPAPER_FADE_PASS");
                Qt.quit();
            }
        }
    }
}
