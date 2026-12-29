import QtQuick
import QtTest
import Quickshell
import "settings"
import "design"
import "Fixture.js" as Fixture

ShellRoot {
    QtObject {
        id: mock
        property bool ready: true
        property bool busy: false
        property var base: Fixture.included
        property var draft: ({})
        property var seen: ({})
        function get(path, fallback) {
            if (fallback === undefined || !Fixture.schema[path]) throw Error("get " + path);
            seen[path] = true;
            return local(path, inherited(path, fallback));
        }
        function inherited(path, fallback) { return base[path] ?? fallback; }
        function local(path, fallback) { return draft[path] ?? fallback; }
        function has(path) { return draft[path] !== undefined; }
        function set(path, value) {
            if (!ready || busy || !Fixture.schema[path]) throw Error("set " + path);
            draft = Object.assign({}, draft, {[path]: value});
        }
        function reset(path) {
            const next = Object.assign({}, draft);
            delete next[path];
            draft = next;
        }
    }
    Window {
        id: win
        visible: true
        width: 498
        height: 2150
        color: Tokens.panel
        UmbrielGeometry {
            id: page
            width: parent.width - 24
            x: 12; y: 12
            source: mock
            link: ({})
        }
        Timer { interval: 160; running: true; onTriggered: test.runChecks() }
        TestCase {
            id: test
            when: false
            function item(name) {
                const target = findChild(page, name);
                if (!target) throw Error("Нет поля " + name);
                return target;
            }
            function click(name) {
                const target = item(name);
                if (!target.enabled || !target.visible) throw Error("Недоступно " + name);
                target.click();
            }
            function typeNumber(path, value) {
                const field = item(path + ".input");
                verify(field.enabled && field.visible);
                field.forceActiveFocus();
                field.selectAll();
                for (const ch of value) keyClick(ch);
                keyClick(Qt.Key_Return);
            }
            function checkPage(tab, name) {
                page.tab = tab;
                wait(60);
                verify(page.implicitHeight > 300 && page.implicitHeight <= win.height);
                const dir = Quickshell.env("HOSHIRA_TEST_SHOTS");
                if (dir) grabImage(win.contentItem).save(dir + "/" + name + ".png");
            }
            function runChecks() {
                checkPage(0, "scrolling");
                compare(Object.keys(mock.draft).length, 0);
                compare(page.extent, 0.5);
                compare(page.presets, [0.333, 0.5, 0.667]);
                mock.busy = true;
                verify(!item("layout.mode.master").enabled);
                mock.busy = false;
                mock.ready = false;
                verify(!item("layout.gap.input").enabled);
                mock.ready = true;
                const original = page.presets;
                typeNumber("layout.extent_presets.1", "62,5");
                compare(mock.draft["layout.extent_presets"], [0.333, 0.625, 0.667]);
                compare(original, [0.333, 0.5, 0.667]);
                typeNumber("layout.scrolling.default_extent_fraction", "125");
                compare(page.extent, 1.25);
                click("layout.scrolling.default_extent_fraction.reset");
                compare(page.extent, 0.5);
                mock.base = ({});
                compare(page.extent, -1);
                mock.base = Fixture.included;
                typeNumber("layout.struts.top", "-65535");
                compare(mock.draft["layout.struts.top"], -65535);
                typeNumber("layout.gap", "501");
                verify(!mock.has("layout.gap"));
                typeNumber("layout.gap", "0");
                compare(mock.draft["layout.gap"], 0);
                click("layout.scrolling.center_underfull_strip");
                compare(mock.draft["layout.scrolling.center_underfull_strip"], false);
                click("layout.scrolling.center_focused.on_overflow");
                click("layout.mode.stacking");
                checkPage(0, "stacking");
                click("layout.stacking.drop_zone_actions.top.maximize");
                compare(mock.draft["layout.stacking.drop_zone_actions.top"], "maximize");
                click("layout.mode.dwindle");
                click("layout.dwindle.preserve_split");
                click("layout.mode.master");
                typeNumber("layout.master.default_width_fraction", "70");
                compare(mock.draft["layout.master.default_width_fraction"], 0.7);
                click("layout.mode.reset");
                compare(page.mode, "scrolling");

                checkPage(1, "windows");
                typeNumber("appearance.outer_border_width", "6");
                typeNumber("appearance.shadow.offset_y", "-16");
                click("appearance.shadow.enabled");
                verify(!item("appearance.shadow.offset_y.input").visible);
                click("appearance.shadow.enabled.reset");
                verify(item("appearance.shadow.offset_y.input").visible);
                mock.set("layout.new_exits_fullscreen", "floating");
                click("layout.new_exits_fullscreen.pinned");
                compare(mock.draft["layout.new_exits_fullscreen"], ["floating", "pinned"]);
                click("layout.new_exits_fullscreen.all");
                compare(mock.draft["layout.new_exits_fullscreen"], "all");
                click("layout.new_exits_fullscreen.floating");
                compare(mock.draft["layout.new_exits_fullscreen"], ["tiled", "pinned"]);

                checkPage(2, "title");
                click("appearance.title_bar.mode.negotiated");
                click("appearance.title_bar.buttons.minimize");
                click("appearance.title_bar.buttons.minimize");
                compare(page.buttons, ["maximize", "close", "minimize"]);
                click("appearance.title_bar.button_size.auto");
                typeNumber("appearance.title_bar.button_size", "60");
                verify(page.buttonSize <= page.barHeight);
                typeNumber("appearance.title_bar.button_size", "24");
                compare(page.buttonSize, 24);
                typeNumber("appearance.title_bar.height", "21");
                compare(page.barHeight, 28);
                click("appearance.title_bar.button_glyph_stroke.auto");
                typeNumber("appearance.title_bar.button_glyph_stroke", "0,75");
                compare(mock.draft["appearance.title_bar.button_glyph_stroke"], 0.75);

                checkPage(3, "tabs");
                click("layout.tabs.default_display.tabbed");
                click("appearance.tab_bar.position.left");
                click("appearance.tab_bar.gap.auto");
                typeNumber("appearance.tab_bar.gap", "50");
                click("appearance.tab_bar.gap.auto");
                compare(mock.draft["appearance.tab_bar.gap"], -1);
                click("appearance.tab_bar.style.indicator");
                verify(!item("appearance.tab_bar.title_format").visible);
                click("appearance.tab_bar.style.titles");
                const field = item("appearance.tab_bar.title_format");
                field.forceActiveFocus();
                field.selectAll();
                keyClick("x");
                compare(mock.draft["appearance.tab_bar.title_format"], "x");

                for (const path of Object.keys(Fixture.schema)) {
                    if (!mock.seen[path]) throw Error("Нет чтения " + path);
                    item(path + ".reset");
                }
                console.log("UMBRIEL_LAYOUT_PASS " + JSON.stringify(mock.draft));
                Qt.quit();
            }
        }
    }
}
