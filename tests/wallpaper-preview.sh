#!/usr/bin/env bash
# Test real preview requests and file replacement without using the user's gallery.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-preview.XXXXXXXX)
trap 'rm -rf -- "$home"' EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_DATA_HOME=$home/data XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$home/none DBUS_SESSION_BUS_ADDRESS=unix:path=$home/none
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET SESSION_MANAGER
export HOSHIRA_TEST_BIN="$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")"
mkdir -m700 "$home/run"
cp -r ui "$home/"
ffmpeg -v error -f lavfi -i testsrc=size=3840x2160:rate=1 -frames:v 2 -threads 1 "$home/%d.png"
cp "$home/1.png" "$home/Кадр #1.png"
cat > "$home/ui/test.qml" <<'QML'
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "services"

ShellRoot {
    Window {
        id: win
        visible: true
        width: 512; height: 288
        readonly property string home: Quickshell.env("HOME")
        readonly property string path: home + "/Кадр #1.png"
        CoreLink { id: core; executable: Quickshell.env("HOSHIRA_TEST_BIN") }
        WallpaperGallery { id: library; link: core; output: "Test" }
        Process {
            id: replace
            command: ["mv", win.home + "/2.png", win.path]
        }
        Loader {
            id: tile
            active: false
            anchors.fill: parent
            sourceComponent: WallpaperPreview {
                original: win.path
                gallery: library
                sourceSize: Qt.size(width, height)
            }
        }
        Image {
            id: reference
            anchors.fill: parent
            cache: false
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectCrop
        }
        Timer {
            interval: 120; running: true
            onTriggered: {
                try { test.exercise(); } catch (e) { console.error(e, e.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function capture(name) {
                wait(100);
                grabImage(win.contentItem).save(win.home + "/" + name + ".png");
            }
            function load(name) {
                tile.active = true;
                tryVerify(() => tile.item?.status === Image.Ready);
                verify(tile.item.cache && tile.item.sourceRevision.length > 0);
                compare(tile.item.thumbnail, "");
                capture(name);
                const version = tile.item.sourceRevision;
                tile.active = false;
                return version;
            }
            function exercise() {
                reference.source = library.fileUrl(win.path);
                tryVerify(() => reference.status === Image.Ready);
                capture("reference");
                reference.source = "";
                const first = load("fresh");
                compare(load("repeat"), first);
                replace.running = true;
                tryVerify(() => !replace.running);
                verify(load("changed") !== first);
                reference.source = library.fileUrl(win.path);
                tryVerify(() => reference.status === Image.Ready);
                capture("replacement");
                console.log("PREVIEW_LOADED");
                Qt.quit();
            }
        }
    }
}
QML
timeout 25 quickshell -p "$home/ui/test.qml" >"$home/result" 2>&1 || { tail -12 "$home/result"; exit 1; }
grep -q PREVIEW_LOADED "$home/result"
cmp "$home/reference.png" "$home/fresh.png"
cmp "$home/reference.png" "$home/repeat.png"
cmp "$home/replacement.png" "$home/changed.png"
if cmp -s "$home/reference.png" "$home/changed.png"; then exit 1; fi
echo WALLPAPER_PREVIEW_PASS
