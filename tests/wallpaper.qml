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
            function exercise() {
                const path = name => Quickshell.env("HOME") + "/" + name + ".ppm";
                const showing = name => wallpaper.front.source.toString().endsWith(name + ".ppm");
                Tokens.prefs = {motion: 200};
                tryVerify(() => showing("red"));
                compare(grabImage(wallpaper).red(10, 10), 255);
                wallpaper.path = path("blue");
                verify(showing("red"));
                tryVerify(() => wallpaper.transitioning && wallpaper.nextFrame.opacity > 0.18);
                const blended = grabImage(wallpaper);
                const red = blended.red(10, 10), blue = blended.blue(10, 10);
                verify(red > 0 && blue > 0 && red + blue >= 253, "Expected two opaque frames");
                wallpaper.path = path("red");
                wallpaper.path = path("green");
                tryVerify(() => showing("green") && !wallpaper.transitioning);
                compare(grabImage(wallpaper).green(10, 10), 255);
                compare(wallpaper.nextFrame.source.toString(), "");
                wallpaper.radius = 40;
                wallpaper.path = path("red");
                tryVerify(() => wallpaper.transitioning);
                Tokens.prefs = {motion: 0};
                tryVerify(() => showing("red") && !wallpaper.transitioning);
                wallpaper.path = path("blue");
                tryVerify(() => showing("blue") && !wallpaper.transitioning);
                wallpaper.radius = 0;
                tryVerify(() => grabImage(wallpaper).blue(10, 10) === 255);
                console.log("WALLPAPER_FADE_PASS");
                Qt.quit();
            }
        }
    }
}
