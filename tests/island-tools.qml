import QtQuick
import Quickshell
import QtTest
import "services"
import "design"
import "layout"
import "modules/island"
import "modules/island/CalendarDays.js" as CalendarDays

ShellRoot {
    WeatherService { id: forecast; city: "" }
    FileShelf { id: files }
    QtObject {
        id: music
        property bool connected: true
        property bool loading: false
        property bool viewOpen: false
        property bool selected: true
        property string error: ""
        property string sourceLabel: ""
        property var player: ({position:0})
        property var snapshot: ({authenticated:true, title:"Test", trackId:"1", albumId:"2",
            artist:"One, Two", artists:[{id:"1",name:"One"},{id:"2",name:"Two"}]})
        signal received(string command, var reply)
        function send(request) {}
    }
    Window {
        id: win
        visible: true
        width: 720
        height: 480
        IslandRegion { id: outline; surface: island; corner: island.radius }
        DynamicIsland {
            id: island
            property string requestedField: ""
            onOpenClockSettings: field => requestedField = field
            shelf: files
            weather: forecast
            outputName: "TEST-1"
            availableWidth: 680
            availableHeight: 422
            compactLimit: 352
            atTop: true
            timeText: "10:30"
            now: new Date()
            online: true
            errorMessage: ""
            searching: false
            launcher: null
            media: QtObject {
                property var yandex: music
                signal beat(real strength)
                property real cpu: 0
                property bool available: false
                property real volume: 0
                property bool muted: false
                property var player: null
                property bool playing: false
                property bool controlsVisible: false
                property string currentLine: ""
                property real lineProgress: 0
                property var players: []
                property real position: 0
                property bool monitoring: false
                property real energy: 0
            }
        }
        Timer { interval: 100; running: true; onTriggered: { try { test.runChecks(); } catch(e) { console.error(e.stack); Qt.quit(); } } }
        TestCase {
            id: test
            when: false
            function findButton(root, text) {
                if (!root.visible) return null;
                if (root.text === text && root.click) return root;
                for (const child of root.children) {
                    const found = findButton(child, text);
                    if (found) return found;
                }
                return null;
            }
            function clickButton(text) {
                const button = findButton(island, text);
                verify(!!button, text);
                mouseClick(button);
                wait(160);
            }
            function checkCorners() {
                const r = Math.round(island.radius);
                verify(outline.regions.length >= r);
                for (let i = 0; i < r; ++i) {
                    const strip = outline.regions[i];
                    compare(strip.x * 2 + strip.width, island.width);
                    compare(strip.y * 2 + strip.height, island.height);
                    verify(Math.hypot(r-strip.x-.5, r-i-.5) <= r);
                    verify(Math.hypot(r-strip.x+.5, r-i-.5) > r);
                }
            }
            function runChecks() {
                checkCorners();
                verify(CalendarDays.isDayOff(new Date(2026,11,31)));
                verify(CalendarDays.isDayOff(new Date(2027,0,7)));
                verify(!CalendarDays.isDayOff(new Date(2027,1,20)));
                verify(CalendarDays.isDayOff(new Date(2027,1,22)));
                verify(CalendarDays.isDayOff(new Date(2027,10,5)));
                verify(CalendarDays.isDayOff(new Date(2027,10,6)));
                verify(!CalendarDays.isDayOff(new Date(2027,10,8)));
                forecast.refresh();
                wait(700);
                verify(!forecast.loading);
                compare(forecast.temperature, null);
                forecast.city = "Петропавловск-Камчатский";
                tryCompare(forecast, "temperature", -3);
                compare(forecast.days.length, 7);
                compare(forecast.days[1].summary, "Снег");
                compare(forecast.place, "Петропавловск-Камчатский, RU");
                compare(forecast.phase, "dusk");
                compare(forecast.hours.length, 7);
                compare(forecast.hours[0].time, "17:00");
                compare(forecast.hours[6].rain, null);
                compare(forecast.forecast.wind, "3 м/с СЗ");
                compare(forecast.phaseAt("2026-12-27T06:12","2026-12-27T06:30","",false),"dawn");
                compare(forecast.phaseAt("2026-12-27T23:12","","",false),"night");
                compare(forecast.phaseAt("2026-12-27T12:12","","",true),"day");
                const info = findChild(island, "compactInfo");
                mouseMove(win.contentItem, win.width - 2, win.height - 2);
                island.close();
                tryCompare(island, "progress", 0);
                tryVerify(() => info.visible && info.forecast && info.text.startsWith("-3°"), 6500);
                mouseClick(info);
                tryCompare(island, "pane", "weather");
                tryCompare(island, "progress", 1);
                clickButton("Назад");
                mouseMove(island,28,20);
                island.expanded = true;
                tryCompare(island, "progress", 1);
                wait(160);
                checkCorners();
                const cityLabel = findChild(island, "weatherCity");
                verify(cityLabel && !cityLabel.truncated && cityLabel.text === forecast.city);
                const scene = findChild(island, "weatherScene");
                const original = forecast.forecast;
                for (const phase of ["night", "dawn", "day", "dusk"]) {
                    forecast.forecast = Object.assign({}, original, {phase});
                    tryVerify(() => scene.ready && scene.loaded.toString().endsWith(phase + ".webp"));
                    for (const [code, cell] of [[0,0], [2,1], [45,2], [61,3], [71,4], [86,4], [95,5]]) {
                        forecast.forecast = Object.assign({}, original, {phase,code});
                        compare(scene.cell, cell);
                    }
                }
                forecast.forecast = original;
                clickButton("Погода");
                clickButton("›");
                clickButton("‹");
                clickButton("Неделя");
                clickButton("По часам");
                clickButton("Назад");
                forecast.refresh();
                tryVerify(() => !forecast.loading && !!forecast.issue);
                compare(forecast.temperature, -3);
                forecast.city = "Unknown";
                tryVerify(() => forecast.issue.includes("не найден"));
                forecast.city = "";
                compare(forecast.temperature, null);
                compare(forecast.days.length, 0);
                mouseMove(win.contentItem, win.width - 2, win.height - 2);
                island.close();
                tryVerify(() => !island.busy);
                Tokens.prefs = {island:{hidden:["date","track"]}};
                island.media.player = {trackTitle:"Ночной город", identity:"Example"};
                island.media.controlsVisible = true;
                verify(!info.visible && !island.heldTitle);
                verify(island.clockOnly);
                Tokens.prefs = {island:{hidden:["date"]}};
                tryCompare(info, "text", "Ночной город");
                island.media.controlsVisible = false;
                island.media.player = null;
                Tokens.prefs = {};
                verify(!files.add(["https://example.org/a", "file://evil/a", "file:///tmp/../a", "file:///tmp/%00"]));
                verify(files.add(["file:///tmp/Тест%20%23", "file:///tmp/Тест%20%23"]));
                compare(files.entries.length, 1);
                compare(files.entries[0].name, "Тест #");
                compare(files.entries[0].uri, "file:///tmp/%D0%A2%D0%B5%D1%81%D1%82%20%23");
                files.remove(files.entries[0].uri);
                compare(files.entries.length, 0);
                verify(files.add(Array.from({length:64}, (_,i) => "file:///tmp/item" + i)));
                compare(files.entries.length, files.capacity);
                files.clear();
                compare(files.entries.length, 0);
                mouseMove(island, 28, 20);
                island.expanded = true;
                tryCompare(island, "progress", 1);
                verify(!findButton(island, "Полка"));
                Tokens.prefs = {island:{shelf_middle:false}};
                mouseClick(island, 28, 16, Qt.MiddleButton);
                compare(island.pane, "home");
                Tokens.prefs = {};
                mouseClick(island, 28, 16, Qt.MiddleButton);
                wait(160);
                compare(island.pane, "shelf");
                files.add(["file:///tmp/test","file:///tmp/test2"]);
                verify(island.shelfSelected);
                tryCompare(island.shelfView, "activeFocus", true);
                keyClick(Qt.Key_Down);
                compare(island.shelfView.selectedIndex, 0);
                keyClick(Qt.Key_Space);
                compare(island.shelfView.previewing, true);
                keyClick(Qt.Key_Right);
                compare(island.shelfView.selectedIndex, 1);
                island.navigateBack();
                compare(island.shelfView.previewing, false);
                compare(island.pane, "shelf");
                wait(60);
                clickButton("Очистить");
                compare(files.entries.length, 0);
                clickButton("Назад");
                clickButton("Выбрать город");
                compare(island.requestedField, "Погода");
                compare(island.expanded, false);
                island.expanded = true;
                compare(island.pane, "home");
                island.pane = "yandex";
                tryVerify(() => !!findChild(island,"musicFooter"));
                // The expanding viewport must not instantiate a compact transport first.
                verify(!findChild(island,"musicFooter").visible);
                tryCompare(island,"height",island.musicHeight);
                verify(!findChild(island,"musicFooter").visible);
                mouseClick(findChild(island,"musicOptions"));
                tryVerify(() => !!findChild(island,"musicQuality-best"));
                island.navigateBack();
                compare(island.pane, "yandex");
                mouseClick(findChild(island,"mainTitle"));
                tryVerify(() => !!findChild(island,"albumDetails")?.visible);
                island.navigateBack();
                compare(island.pane, "yandex");
                tryVerify(() => findChild(island,"mainArtist").visible);
                mouseClick(findChild(island,"mainArtist"));
                tryCompare(island,"popupOpen",true);
                tryVerify(() => !!findChild(win.contentItem,"artistMenu-1"));
                const choice = findChild(win.contentItem,"artistMenu-1");
                verify(!!choice);
                mouseMove(choice, 12, 12);
                wait(850);
                verify(island.expanded && island.popupOpen && island.held);
                mouseMove(win.contentItem, 710, 470);
                wait(750);
                verify(island.expanded && island.popupOpen);
                mouseClick(win.contentItem, 710, 470);
                tryCompare(island,"popupOpen",false);
                tryCompare(island,"expanded",false);
                console.log("ISLAND_TOOLS_PASS");
                Qt.quit();
            }
        }
    }
}
