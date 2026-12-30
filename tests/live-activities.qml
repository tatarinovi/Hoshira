pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "services"
import "modules/island"
import "design"

ShellRoot {
    CoreLink { id: core }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    Notices { id: inbox; link: core; islandAvailable: true }
    WeatherService { id: weatherData; city: "" }
    FileShelf { id: files }
    Window {
        id: win
        visible: true
        width: 840
        height: 510
        color: Tokens.panel
        Image { anchors.fill: parent; source: "assets/dusk.png"; fillMode: Image.PreserveAspectCrop }
        DynamicIsland {
            id: island
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            notifications: inbox
            shelf: files
            weather: weatherData
            availableWidth: win.width - 16
            availableHeight: win.height - 24
            compactLimit: 448
            outputName: "TEST"
            atTop: true
            timeText: "10:30"
            now: new Date(2026, 11, 28, 10, 30)
            online: core.ready
            errorMessage: core.errorMessage
            searching: false
            launcher: null
            media: QtObject {
                signal beat(real strength)
                property real cpu: 0
                property var player: null
                property var players: []
                property real position: 0
                property bool controlsVisible: false
                property bool playing: false
                property bool dashboardIdle: true
                property string currentLine: ""
                property real lineProgress: 0
                property bool monitoring: false
                property real energy: 0
            }
        }
        Timer {
            interval: 170
            running: true
            onTriggered: {
                try { test.check(); }
                catch (e) { console.error(e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function shot(name) {
                const dir = Quickshell.env("HOSHIRA_TEST_SHOTS");
                if (!dir) return;
                wait(360);
                let saved = false;
                win.contentItem.grabToImage(r => saved = r.saveToFile(dir + "/" + name + ".png"));
                tryVerify(() => saved);
            }
            function check() {
                tryVerify(() => core.ready && !core.needsUpdate && island.task?.percent === 64);
                const phase = findChild(island, "activityPhase");
                const value = findChild(island, "activityValue");
                compare(phase.text, "Архив проекта");
                compare(value.text, "64%");
                shot("script-compact");
                core.send({v: 1, op: "progress_set", id: "archive", percent: null, detail: "Проверка"});
                tryCompare(value, "text", "");
                compare(island.task.percent, null);
                compare(island.task.detail, "Проверка");
                core.send({v: 1, op: "progress_set", id: "archive", percent: 76, detail: "Сжатие файлов"});
                tryCompare(value, "text", "76%");
                core.send({v: 1, op: "progress_set", id: "index", title: "Поиск документов", detail: "Индексация"});
                tryVerify(() => core.progressTasks.length === 2);
                mouseMove(island, 60, 10);
                island.expanded = true;
                tryVerify(() => island.progress === 1);
                const deck = findChild(island, "activityDeck");
                tryCompare(deck, "count", 2);
                const index = findChild(deck, "activityTile:task:script:index");
                compare(findChild(index, "activityCounter").text, "");
                const archive = findChild(deck, "activityTile:task:script:archive");
                compare(findChild(archive, "activityCounter").text, "76%");
                shot("script-deck");
                mouseClick(findChild(archive, "activityAction:task:script:archive"));
                tryCompare(island, "pane", "tasks");
                const rows = findChild(island, "islandTasks");
                tryCompare(rows, "count", 2);
                shot("script-tasks");
                tryVerify(() => !!rows.itemAtIndex(1));
                const previous = rows.itemAtIndex(1);
                const literal = "<b>Архив</b> & <файлы>";
                core.send({v: 1, op: "progress_set", id: "archive", title: literal, percent: 77});
                tryVerify(() => rows.itemAtIndex(1)?.entry?.percent === 77);
                verify(previous === rows.itemAtIndex(1));
                const title = findChild(previous, "taskTitle");
                compare(title.text, literal);
                compare(title.textFormat, Text.PlainText);
                core.send({v: 1, op: "set", key: "do_not_disturb", value: true});
                tryCompare(island, "pane", "home");
                verify(!island.allowTasks);
                core.send({v: 1, op: "set", key: "do_not_disturb", value: false});
                tryCompare(island, "allowTasks", true);
                core.desktop = {active_casts: 1, casts_ready: true};
                tryCompare(island, "allowTasks", false);
                core.desktop = {active_casts: 0, casts_ready: true};
                tryCompare(island, "allowTasks", true);
                core.setOption("island", {hidden: ["tasks"]});
                tryCompare(island, "allowTasks", false);
                core.setOption("island", {hidden: []});
                tryCompare(island, "allowTasks", true);
                core.send({v: 1, op: "progress_remove", id: "index"});
                tryVerify(() => core.progressTasks.length === 1);
                core.send({v: 1, op: "progress_finish", id: "archive"});
                tryVerify(() => core.progressTasks[0]?.percent === 100);
                core.send({v: 1, op: "progress_remove", id: "archive"});
                tryVerify(() => !core.progressTasks.length && !island.showingActivity);
                verify(!inbox.banner && !core.notices.length);
                console.log("LIVE_ACTIVITIES_PASS");
            }
        }
    }
}
