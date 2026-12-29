import QtQuick
import QtTest
import Quickshell
import "settings"

ShellRoot {
    QtObject {
        id: profile
        readonly property var shared: ({
            "hot_corners.top_left.enabled": true,
            "hot_corners.top_left.action": "overview-open",
            "hot_corners.top_left.delay_ms": 425,
            "overview.zoom": 0.35
        })
        property var edits: ({"hot_corners.bottom_right.action":"window-focus-next",
                              "hot_corners.bottom_right.enabled":true})
        function inherited(key, fallback) { return shared[key] ?? fallback; }
        function get(key, fallback) { return edits[key] ?? inherited(key, fallback); }
        function has(key) { return edits[key] !== undefined; }
        function set(key, value) { edits = Object.assign({}, edits, {[key]: value}); }
        function reset(key) {
            const next = Object.assign({}, edits);
            delete next[key];
            edits = next;
        }
    }

    Window {
        id: window
        visible: true
        width: 690
        height: view.implicitHeight
        color: "#202835"
        UmbrielOverview { id: view; width: parent.width; source: profile; link: null }
        Timer {
            interval: 220
            running: true
            onTriggered: {
                try { test.check(); } catch (e) { console.error(e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function field(name) {
                const result = findChild(view, name);
                verify(!!result, "Missing: " + name);
                return result;
            }
            function check() {
                const path = Quickshell.env("HOSHIRA_OVERVIEW_TEST_IMAGE");
                if (path) grabImage(window.contentItem).save(path);
                compare(field("overview.zoom").current, 35);
                field("overview.zoom").edited(75);
                compare(profile.edits["overview.zoom"], 0.75);
                field("overview.zoom").edited(35);
                verify(!profile.has("overview.zoom"));
                field("overview.titles").edited(false);
                compare(profile.edits["overview.titles"], false);
                field("overview.spread.all_outputs").edited(false);
                compare(profile.edits["overview.spread.all_outputs"], false);
                field("overview.shortcuts").edited(false);
                verify(!field("overview.shortcut_keys").visible);
                field("general.xwayland").edited(false);
                verify(!field("general.xwayland_native_resolution").visible);
                field("general.xwayland").edited(true);
                verify(!profile.has("general.xwayland"));
                const confirmation = field("screencast.disable_dynamic_confirmation");
                verify(confirmation.current);
                confirmation.edited(false);
                compare(profile.edits[confirmation.objectName], true);
                confirmation.edited(true);
                verify(!profile.has(confirmation.objectName));

                compare(field("corner-delay").current, 425);
                field("corner-off").click();
                compare(profile.edits["hot_corners.top_left.enabled"], false);
                field("corner-reset").click();
                verify(!profile.has("hot_corners.top_left.enabled"));
                field("corner-custom").click();
                const command = field("corner-input");
                command.selectAll();
                keyClick(Qt.Key_Backspace);
                compare(command.text, "");
                compare(profile.edits["hot_corners.top_left.enabled"], false);
                field("corner-reset").click();
                field("corner-top_right").click();
                field("corner-overview-open spread").click();
                compare(profile.edits["hot_corners.top_right.action"], "overview-open spread");
                compare(profile.edits["hot_corners.top_right.enabled"], true);
                field("corner-delay").edited(0);
                compare(profile.edits["hot_corners.top_right.delay_ms"], 0);
                field("corner-bottom_right").click();
                compare(field("corner-input").text, "window-focus-next");
                field("corner-off").click();
                compare(profile.edits["hot_corners.bottom_right.action"], "window-focus-next");
                field("corner-custom").click();
                compare(profile.edits["hot_corners.bottom_right.enabled"], true);
                field("corner-bottom_left").click();
                field("corner-custom").click();
                for (const ch of "overview-open spread") keyClick(ch);
                compare(command.text, "overview-open spread");
                compare(profile.edits["hot_corners.bottom_left.action"], "overview-open spread");
                field("corner-reset").click();
                verify(!profile.has("hot_corners.bottom_left.action"));
                verify(!profile.has("hot_corners.bottom_left.enabled"));
                compare(profile.get("hot_corners.top_left.action", ""), "overview-open");
                console.log("UMBRIEL_OVERVIEW_PASS");
            }
        }
    }
}
