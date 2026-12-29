import QtQuick
import QtTest
import Quickshell
import "settings"

ShellRoot {
    QtObject {
        id: mock
        property bool ready: true
        property bool busy: false
        readonly property var base: ({
            general: {autostart: ["/opt/Hoshira/dev umbriel", "kitty"]},
            output: {"DP.1": {workspaces: ["Чат", "Код"]}, "HDMI-A-1": {workspaces: 4}},
            workspace: [{name: "Код", home_output: "DP.1"}],
            workspaces: {back_and_forth: true}
        })
        property var data: ({})
        function parts(path) { return Array.isArray(path) ? path : path.split(".") }
        function read(obj, path, fallback) {
            return parts(path).reduce((value, key) => value?.[key], obj) ?? fallback;
        }
        function inherited(path, fallback) { return read(base, path, fallback) }
        function local(path, fallback) { return read(data, path, fallback) }
        function has(path) { return local(path, undefined) !== undefined }
        function get(path, fallback) {
            if (path === "workspace" && has(path))
                return data.workspace.length ? base.workspace.concat(data.workspace) : [];
            if (path === "output") {
                const merged = Object.assign({}, base.output);
                for (const [key, item] of Object.entries(data.output ?? {}))
                    merged[key] = Object.assign({}, merged[key], item);
                return merged;
            }
            return local(path, inherited(path, fallback));
        }
        function reset(path) { set(path, undefined) }
        function set(path, value) {
            const copy = JSON.parse(JSON.stringify(data));
            const keys = parts(path);
            const last = keys.pop();
            let obj = copy;
            for (const key of keys) obj = obj[key] ?? (obj[key] = {});
            if (value === undefined) delete obj[last];
            else obj[last] = value;
            data = copy;
        }
    }

    Window {
        visible: true
        width: 640
        height: 920
        UmbrielWorkspaces {
            id: board
            width: parent.width
            source: mock
            link: ({desktop: null})
        }
        UmbrielAutostart {
            id: apps
            width: parent.width
            visible: false
            source: mock
            link: ({})
        }
        Timer {
            interval: 140
            running: true
            onTriggered: {
                try { test.check(); } catch (e) { console.error(e, e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function button(root, text) {
                if (!root.visible) return null;
                if (root.text === text && root.click) return root;
                for (const child of root.children) {
                    const found = button(child, text);
                    if (found) return found;
                }
                return null;
            }
            function click(root, text) {
                const target = button(root, text);
                verify(!!target && target.enabled, "Нет доступной кнопки «" + text + "»");
                target.click();
            }
            function check() {
                const before = JSON.stringify(mock.base);
                const editor = findChild(board, "umbrielWorkspaceRule");
                const label = findChild(board, "umbrielWorkspaceName");
                const monitor = findChild(board, "umbrielRuleOutput");
                const order = findChild(board, "umbrielRuleOrder");
                const gap = findChild(board, "umbrielRuleGap");
                const output = findChild(board, "umbrielWorkspaceOutput");
                const name = findChild(board, "umbrielOutputWorkspace");
                verify(board.implicitHeight > 200 && board.enabled);
                compare(board.rules.length, 1);
                click(board, "Добавить стол");
                label.text = "Код";
                verify(!!editor.problem);
                label.text = "Чат";
                monitor.text = "HDMI-A-1";
                verify(!!editor.problem);
                label.text = "Игры";
                order.text = "-2";
                editor.persistent = false;
                click(editor, "Деление");
                click(editor, "В список");
                compare(mock.data.workspace, [{name:"Игры", home_output:"HDMI-A-1", order:-2, persistent:false, layout:{mode:"dwindle"}}]);
                compare(board.rules.length, 2);

                click(board, "Правило по номеру");
                editor.position = 2;
                monitor.text = "DP.1";
                gap.text = "0";
                click(editor, "В список");
                compare(mock.data.workspace[1], {index:2, output:"DP.1", layout:{gap:0}});
                click(board, "Ниже");
                compare(mock.data.workspace[0].index, 2);
                click(board, "Правило по номеру");
                editor.position = 2;
                monitor.text = "dp.1";
                verify(!!editor.problem);
                click(editor, "Отмена");
                const original = {name:"А", layout:{mode:"stacking", gap:10, struts:{top:3}}};
                mock.set("workspace", [original]);
                click(board, "Изменить");
                label.text = "Б";
                gap.text = "";
                click(editor, "Наследовать");
                click(editor, "Готово");
                compare(mock.data.workspace, [{name:"Б", layout:{struts:{top:3}}}]);
                compare(original.layout.gap, 10);
                click(board, "Удалить");
                click(board, "Удалить");
                verify(!mock.has("workspace"));
                compare(board.rules.length, 1);
                mock.set("workspace", []);
                verify(board.masked);
                click(board, "Снять пустой список");
                compare(board.rules.length, 1);

                compare(output.output, "DP.1");
                click(output, "Ниже");
                compare(mock.data.output["DP.1"].workspaces, ["Код", "Чат"]);
                click(output, "Изменить");
                name.text = "Чат";
                verify(!!output.problem);
                name.text = "Почта";
                click(output, "Переименовать");
                compare(output.names, ["Почта", "Чат"]);
                click(output, "Снять локальный режим и список");
                compare(output.names, ["Чат", "Код"]);
                click(output, "HDMI-A-1");
                compare(output.mode, "fixed");
                click(output, "Список имён");
                name.text = "Чат";
                verify(!!output.problem);
                name.text = "Музыка";
                click(output, "Добавить имя");
                compare(output.names, ["Музыка"]);
                click(output, "Удалить");
                click(output, "Удалить");
                compare(output.mode, "global");
                click(output, "По горизонтали");
                compare(mock.data.output["HDMI-A-1"].workspace_axis, "horizontal");
                click(board, "Перенести стол сюда");
                compare(mock.data.workspaces.cross_output_switch, "pull");
                click(board, "Перейти туда");
                verify(!mock.has("workspaces.cross_output_switch"));

                board.visible = false;
                apps.visible = true;
                verify(apps.implicitHeight > 80 && apps.shellCount === 1);
                const command = findChild(apps, "umbrielCommand");
                click(apps, "Своя команда");
                command.text = "exec ~/.local/bin/hoshira start";
                verify(!!apps.problem);
                command.text = "kitty";
                verify(!!apps.problem);
                click(apps, "Отмена");
                verify(!mock.has(apps.path));
                click(apps, "Выбрать приложение");
                tryVerify(() => !!button(apps, "Тестовый редактор"));
                click(apps, "Тестовый редактор");
                compare(command.text, "gtk-launch test.editor.desktop");
                click(apps, "В список");
                compare(apps.commands, [...mock.base.general.autostart, "gtk-launch test.editor.desktop"]);
                click(apps, "Ниже");
                click(apps, "Изменить");
                command.text = "kitty --hold";
                click(apps, "Готово");
                compare(apps.commands, ["kitty --hold", "/opt/Hoshira/dev umbriel", "gtk-launch test.editor.desktop"]);
                click(apps, "Удалить");
                click(apps, "Удалить");
                compare(apps.commands, ["/opt/Hoshira/dev umbriel", "gtk-launch test.editor.desktop"]);
                click(apps, "Вернуть из подключённого файла");
                compare(apps.commands, mock.base.general.autostart);
                mock.busy = true;
                verify(!board.enabled && !apps.enabled);
                mock.busy = false;
                mock.ready = false;
                verify(!board.enabled && !apps.enabled);
                compare(JSON.stringify(mock.base), before);
                console.log("UMBRIEL_STARTUP_PASS");
            }
        }
    }
}
