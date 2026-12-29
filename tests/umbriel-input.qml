import QtQuick
import Quickshell
import QtTest
import "settings"

ShellRoot {
    QtObject {
        id: mock
        property bool ready: true
        property bool busy: false
        readonly property var base: ({
            "input.keyboard.layout": "us,ru",
            "input.keyboard.variant": "intl,phonetic",
            "input.keyboard.options": "compose:ralt,grp:alt_shift_toggle,grp_led:scroll",
            "input.keyboard.numlock_toggle": true,
            "input.mouse.scroll_factor": 1.5,
            "input.touchpad.scroll_factor": {vertical: 2, horizontal: 1.5},
            "input.device": [{name: "Inherited", tap: true}]
        })
        property var draft: ({})
        function inherited(path, fallback) { return base[path] ?? fallback; }
        function local(path, fallback) { return draft[path] ?? fallback; }
        function has(path) { return draft[path] !== undefined; }
        function get(path, fallback) {
            if (fallback === undefined) throw new Error("Missing fallback " + path);
            if (typeof base[path] === "object" && typeof draft[path] === "object" && !Array.isArray(draft[path]))
                return Object.assign({}, base[path], draft[path]);
            return local(path, inherited(path, fallback));
        }
        function set(path, value) { draft = Object.assign({}, draft, {[path]: value}); }
        function reset(path) {
            const copy = Object.assign({}, draft);
            delete copy[path];
            draft = copy;
        }
    }
    Window {
        visible: true
        width: 620
        height: 850
        UmbrielInput { id: page; width: parent.width; source: mock; link: ({}) }
        Timer {
            interval: 200
            running: true
            onTriggered: {
                try {
                    test.exercise();
                    console.log("UMBRIEL_INPUT_PASS");
                } catch (error) {
                    console.error(error, error.stack);
                }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function find(item, accept) {
                if (!item.visible) return null;
                if (accept(item)) return item;
                for (const child of item.children) {
                    const result = find(child, accept);
                    if (result) return result;
                }
                return null;
            }
            function row(path) {
                const item = find(page, obj => obj.objectName === path);
                if (!item) throw new Error("No row " + path);
                return item;
            }
            function button(label, parent = page) {
                const item = find(parent, obj => obj.text === label && !!obj.click);
                if (!item) throw new Error("No button " + label);
                return item;
            }
            function reset(path) {
                const item = find(row(path), obj => !!obj.field && !!obj.click);
                verify(item.enabled);
                item.click();
            }
            function exercise() {
                compare(page.tab, 0);
                verify(page.implicitHeight > 500);
                compare(Object.keys(mock.draft).length, 0);
                mock.busy = true;
                verify(!page.enabled);
                mock.busy = false;
                mock.ready = false;
                verify(!page.enabled);
                mock.ready = true;
                button("Ниже").click();
                compare(mock.draft["input.keyboard.layout"], "ru,us");
                compare(mock.draft["input.keyboard.variant"], "phonetic,intl");
                button("Убрать").click();
                compare(mock.draft["input.keyboard.layout"], "us");
                compare(mock.draft["input.keyboard.variant"], "intl");
                button("Русская · ru").click();
                compare(mock.draft["input.keyboard.layout"], "us,ru");
                button("Super + Space").click();
                compare(mock.draft["input.keyboard.options"], "compose:ralt,grp_led:scroll,grp:win_space_toggle");
                button("Super + Space").click();
                compare(mock.draft["input.keyboard.options"], "compose:ralt,grp_led:scroll");
                button("Для каждого окна").click();
                button("Выкл.", row("input.keyboard.numlock_toggle")).click();
                compare(mock.draft["input.keyboard.numlock_toggle"], false);
                reset("input.keyboard.numlock_toggle");
                verify(!mock.has("input.keyboard.numlock_toggle"));
                verify(button("Вкл.", row("input.keyboard.numlock_toggle")).selected);
                button("Мышь").click();
                compare(page.tab, 1);
                button("Всегда").click();
                button("Адаптивное").click();
                button("Средняя").click();
                compare(mock.draft["input.focus.follows_mouse"], "always");
                compare(mock.draft["input.mouse.accel_profile"], "adaptive");
                compare(mock.draft["input.mouse.scroll_button"], "MouseMiddle");
                button("По осям").click();
                compare(mock.draft["input.mouse.scroll_factor"], {horizontal: 1.5, vertical: 1.5});
                const factor = mock.draft["input.mouse.scroll_factor"];
                row("input.mouse.scroll_factor").update(2.25);
                compare(mock.draft["input.mouse.scroll_factor"], {horizontal: 1.5, vertical: 2.25});
                compare(factor.vertical, 1.5);
                button("Общая").click();
                compare(mock.draft["input.mouse.scroll_factor"], 2.25);
                button("Тачпад").click();
                button("У края").click();
                button("До касания").click();
                compare(mock.draft["input.touchpad.scroll_method"], "edge");
                compare(mock.draft["input.touchpad.drag_lock"], "sticky");
                const name = find(page, obj => obj.placeholderText === "Имя устройства");
                name.text = "Inherited";
                verify(!button("Добавить").enabled);
                name.text = "Test pad";
                button("Добавить").click();
                const old = mock.draft["input.device"];
                button("Два пальца", row("device.scroll_method")).click();
                compare(old, [{name: "Test pad"}]);
                compare(mock.draft["input.device"], [{name: "Test pad", scroll_method: "two_finger"}]);
                reset("device.scroll_method");
                compare(mock.draft["input.device"], [{name: "Test pad"}]);
                button("Удалить правило").click();
                verify(!mock.has("input.device"));
                button("Жесты").click();
                const path = "input.touchpad.gestures.four_finger.down";
                verify(button("Обзор окон", row(path)).selected);
                button("Выкл.", row(path)).click();
                compare(mock.draft[path], "none");
                reset(path);
                verify(button("Обзор окон", row(path)).selected);
                mock.draft = ({});
                button("Клавиатура").click();
                compare(row("input.keyboard.options").current, mock.base["input.keyboard.options"]);
            }
        }
    }
}
