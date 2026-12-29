import QtQuick
import QtTest
import Quickshell
import "settings"

ShellRoot {
    QtObject {
        id: draft
        property bool ready: false
        property bool busy: false
        readonly property var files: ["/usr/share/umbriel/config.toml", "custom.toml"]
        readonly property var included: ({
            "appearance.blur.radius": 3,
            "effects.preset": { pulse: {kind: "border"}, trail: {kind: "cursor"} },
            "effects.pool": { edges: {kind: "border"} },
            "effects.border": "pulse",
            "animation.springs": { gentle: {damping: 1, stiffness: 800} },
            "animation.beziers": { quick: [0.2, 0, 0.1, 1] },
            "animation.windows_out.duration_ms": 350
        })
        property var values: ({
            "include.files": files,
            "include.optional.files": ["/usr/share/umbriel/effects/cursor/trail/effect.toml"],
            "appearance.blur.radius": 9
        })
        function inherited(path, fallback) { return included[path] ?? fallback; }
        function local(path, fallback) { return values[path] ?? fallback; }
        function get(path, fallback) { return local(path, inherited(path, fallback)); }
        function has(path) { return values[path] !== undefined; }
        function set(path, value) { values = Object.assign({}, values, {[path]: value}); }
        function reset(path) {
            const next = Object.assign({}, values);
            delete next[path];
            values = next;
        }
    }
    Window {
        visible: true
        width: 470
        height: 850
        UmbrielEffects { id: effects; width: parent.width; source: draft; link: ({}) }
        UmbrielMotion { id: motion; width: parent.width; source: draft; link: ({}); visible: false }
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
            function control(name) {
                const item = findChild(effects.visible ? effects : motion, name);
                verify(!!item, "Нет поля " + name);
                return item;
            }
            function click(name) {
                const item = control(name);
                verify(item.enabled && item.visible, "Недоступно " + name);
                item.click();
            }
            function input(name, value) {
                const field = control(name + "-input");
                verify(field.visible, name);
                field.text = String(value);
                field.submit();
            }
            function exercise() {
                verify(!effects.enabled && !motion.enabled);
                draft.ready = true;
                verify(effects.enabled && motion.enabled);
                draft.busy = true;
                verify(!effects.enabled && !motion.enabled);
                draft.busy = false;
                verify(effects.implicitHeight > 600);
                const radius = control("appearance.blur.radius");
                compare(radius.current, 9);
                compare(radius.resetValue, 3);
                radius.edited(3);
                verify(!draft.has("appearance.blur.radius"));
                compare(radius.current, 3);
                input("appearance.blur.radius", 101);
                compare(radius.current, 3);
                input("appearance.blur.radius", 12);
                input("appearance.blur.passes", 0);
                input("appearance.blur.brightness", 125);
                input("appearance.blur.contrast", 0);
                input("appearance.blur.saturation", 200);
                input("appearance.blur.noise", 1.5);
                compare(draft.values["appearance.blur.noise"], 0.015);
                compare(draft.values["appearance.blur.brightness"], 1.25);
                control("appearance.blur.enabled").edited(false);
                verify(!radius.visible);
                control("appearance.blur.enabled").edited(true);
                verify(!draft.has("appearance.blur.enabled"));
                control("appearance.blur.optimized").edited(false);
                control("appearance.blur.client_requests").edited(false);
                verify(!findChild(effects, "effects.cursor-edges"));
                verify(!findChild(effects, "effects.window-pulse"));
                click("effects.border-");
                compare(draft.values["effects.border"], "");
                click("effects.border-reset");
                compare(control("effects.border").current, "pulse");
                click("effects.border-edges");
                click("effects.cursor-trail");
                compare(draft.values["include.files"].length, 2);
                click("effects.cursor-trail-path");
                click("effects.window-scanlines");
                click("effects.screen-vignette");
                click("effects.screen_cast-vignette");
                compare(draft.values["include.files"].length, 5);
                compare(draft.files.length, 2);
                control("effects.in_capture").edited(true);
                control("effects.border_unfocused").edited(true);
                input("effects.max_fps", 144);

                effects.visible = false;
                motion.visible = true;
                wait(30);
                verify(motion.implicitHeight > 500);
                const open = "animation.windows_in.";
                compare(control(open + "curve").current, "spring:1,900");
                click("animation.curve-linear");
                input("animation.duration_ms", 430);
                compare(control(open + "curve").current, "linear");
                compare(control(open + "duration_ms").current, 430);
                click(open + "style-slide");
                verify(!control(open + "scale").visible);
                click(open + "style-popin");
                input(open + "scale", 65);
                compare(draft.values[open + "scale"], 0.65);
                click(open + "curve-spring:1,900");
                input(open + "curve-damping", 0.75);
                input(open + "curve-stiffness", 1300);
                compare(draft.values[open + "curve"], "spring:0.75,1300");
                verify(!control(open + "duration_ms").visible);
                click(open + "effect-reveal");
                verify(!control(open + "style").visible);
                click("umbriel-event-windows_out");
                const close = "animation.windows_out.";
                verify(!findChild(motion, close + "style-none"));
                compare(control(close + "duration_ms").current, 350);
                input(close + "duration_ms", 10001);
                compare(control(close + "duration_ms").current, 350);
                input(close + "duration_ms", 310);
                click(close + "curve-0.25,0.1,0.25,1");
                const bezier = control(close + "curve-bezier");
                bezier.text = "2,0,0,1";
                bezier.editingFinished();
                compare(draft.values[close + "curve"], "0.25,0.1,0.25,1");
                bezier.text = "0.3, 0, 0.8, 1";
                bezier.editingFinished();
                compare(draft.values[close + "curve"], "0.3,0,0.8,1");
                click("umbriel-event-workspaces");
                click("animation.workspaces.effect-workspace_wipe");
                compare(draft.values["animation.workspaces.style"], "reveal");
                click("animation.workspaces.effect-reset");
                verify(!draft.has("animation.workspaces.style") && !draft.has("animation.workspaces.effect"));
                click("animation.workspaces.effect-workspace_wipe");
                for (const key of ["windows_minimize", "windows_resize", "windows_opacity", "dialogs"]) {
                    click("umbriel-event-" + key);
                    verify(!control("animation." + key + ".effect").visible);
                    click("animation." + key + ".curve-gentle");
                    verify(!control("animation." + key + ".duration_ms").visible);
                }
                input("animation.dialogs.dim", 42);
                click("umbriel-event-windows_move");
                click("animation.windows_move.effect-squash");
                click("animation.windows_move.curve-quick");
                click("umbriel-event-layers");
                control("animation.layers.enabled").edited(true);
                click("animation.layers.effect-reveal");
                click("umbriel-event-dim_unfocused");
                input("animation.dim_unfocused.dim", 33);
                click("umbriel-event-scratchpad");
                control("animation.scratchpad.blur").edited(true);
                control("animation.windows_drag.physics").edited(true);
                input("animation.windows_drag.stiffness", 50);
                input("animation.windows_drag.settle_after_pause_s", 0.15);
                control("animation.enabled").edited(false);
                verify(!control("animation.windows_drag.physics").visible);
                control("animation.enabled").edited(true);
                compare(draft.values["include.files"].length, 8);
                console.log("UMBRIEL_MOTION_DRAFT", JSON.stringify(draft.values));
                Qt.quit();
            }
        }
    }
}
