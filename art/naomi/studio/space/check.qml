import QtQuick
import QtTest
import Quickshell
import "PanelLayout.js" as Layout
import "space.js" as Space

ShellRoot {
    QtObject {
        id: core
        property bool ready: true
        property bool needsUpdate: false
        property bool umbriel: true
        property bool privateOutput: false
        property var desktop: null
        function conceals(field, output) { return privateOutput && field === "naomi" && output === "eDP-1"; }
    }
    NaomiPerch { id: live; link: core; enabled: true }

    // На offscreen-выходе имя может быть пустым. Переносим только результат
    // штатного NaomiPerch на тестовый монитор со смещением.
    QtObject {
        id: source
        readonly property var link: core
        readonly property bool enabled: live.enabled
        readonly property var display: ({name: "eDP-1"})
        readonly property bool overview: live.overview
        readonly property bool fullscreen: live.fullscreen
        readonly property rect windowRect: live.windowRect
    }
    QtObject {
        id: bottomPanel
        property string displayName: "eDP-1"
        property bool visible: true
        property bool modalOpen: false
        property bool top: false
        property int barHeight: 56
        property var placement: Layout.place(Layout.plan([[], ["tasks"], []], 1280, {tasks: 464}, 8, 8, 32, 0), 0)
        property var island: null
        function covered(pill) { return false; }
    }
    HoshiraSpace {
        id: bridge
        screens: [{name: "eDP-1", x: -1280, y: 72, width: 1280, height: 800, devicePixelRatio: 1.5}]
        perch: source
        paused: false
        panels: [bottomPanel, {
            displayName: "eDP-1", visible: true, barHeight: 56, top: true, placement: {items: {}},
            island: {width: 350, height: 140, backdrop: {offsetX: 200, offsetY: 8}}
        }]
    }
    Timer {
        interval: 80
        running: true
        onTriggered: {
            try {
                checks.runChecks();
                console.log("NAOMI_SPACE_QML_PASS");
                Qt.quit();
            } catch (error) {
                console.error(error, error.stack);
                Qt.exit(1);
            }
        }
    }
    TestCase {
        id: checks
        when: false
        function runChecks() {
            const output = Quickshell.screens[0].name;
            const box = {x: 100, y: 420, width: 600, height: 300, fullscreen: false};
            const scene = {workspaces: [{focused: true, output}], perches: {[output]: box},
                windows: [{title: "private-title"}]};
            verify(bridge.snapshot.blocked);
            core.desktop = scene;
            compare(bridge.snapshot.screens[0].scale, 1.5);
            compare(bridge.snapshot.window, {x: -1180, y: 492, width: 600, height: 300});
            compare(bridge.snapshot.dock, {x: -880, y: 816, width: 480, height: 56});
            compare(bridge.snapshot.island, {x: -1080, y: 80, width: 350, height: 140});
            verify(!JSON.stringify(bridge.snapshot).includes("private-title"));
            const space = Space.NaomiSpace.create();
            compare(space.update(bridge.snapshot, 0).support, "window");
            bottomPanel.modalOpen = true;
            verify(bridge.snapshot.blocked);
            bottomPanel.modalOpen = false;
            bottomPanel.displayName = "DP-1";
            compare(bridge.snapshot.dock, null);
            bottomPanel.displayName = "eDP-1";
            core.privateOutput = true;
            verify(bridge.snapshot.blocked);
            core.privateOutput = false;
            core.desktop = Object.assign({}, scene, {overview: true});
            verify(bridge.snapshot.overview);
            core.desktop = Object.assign({}, scene, {perches: {[output]: Object.assign({}, box, {fullscreen: true})}});
            verify(bridge.snapshot.fullscreen);
            verify(!space.update(bridge.snapshot, 0).visible);
            // Biri передаёт локальный прямоугольник от NaomiPerch. Окно
            // частично вышло за левую границу закреплённого монитора.
            core.desktop = {workspaces: [{focused: true, output: "DP-1"}]};
            bridge.perch = {link: core, enabled: true, display: source.display,
                overview: false, fullscreen: false, windowRect: Qt.rect(-210, 350, 670, 330)};
            compare(bridge.snapshot.window, {x: -1490, y: 422, width: 670, height: 330});
            compare(space.update(bridge.snapshot, 0).target, {x: -870, y: 422});
            core.desktop = null;
            verify(bridge.snapshot.blocked);
        }
    }
}
