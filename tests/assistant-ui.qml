pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "services"
import "modules/island"
import "design"

ShellRoot {
    QtObject {
        id: apps
        property string output: ""
        readonly property var outputs: [{name:"first"},{name:"second"}]
        readonly property QtObject link: QtObject {
            readonly property var desktop: ({workspaces:[{output:"second",focused:true}]})
            property var preferences: ({pinned_models:[],pinned_sessions:[],recent_models:[]})
            function setOption(key: string, value: var): void {
                const patch = {};
                patch[key] = value;
                preferences = Object.assign({},preferences,patch);
            }
        }
        function close(): void { output=""; }
    }
    AssistantService { id: service; launcher: apps; executable: Quickshell.env("HOME")+"/backend" }
    WeatherService { id: testWeather; city:"" }
    FileShelf { id: testShelf }
    CaptureService { id: recordingFixture; executable: "" }
    Window {
        id: win
        visible: true
        width: 1024
        height: 630
        color: Tokens.panel
        Image { anchors.fill: parent; source: "assets/dusk.png"; fillMode: Image.PreserveAspectCrop }
        DynamicIsland {
            id: island
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            online: true
            atTop: true
            timeText: calendarService ? Qt.formatTime(now, "HH:mm") : "19:08"
            now: new Date()
            errorMessage: ""
            availableWidth: win.width-16
            availableHeight: win.height-28
            compactLimit: 448
            outputName: "second"
            recorder: recordingFixture
            assistant: service
            asking: service.output === outputName
            launcher: apps
            searching: false
            shelf: testShelf
            weather: testWeather
            media: QtObject {
                property var player: null
                property var players: []
                property real position: 0
                property bool controlsVisible: false
                property bool playing: false
                property bool dashboardIdle: !player
                property bool monitoring: false
                property string currentLine: ""
                property real lineProgress: 0
                property real cpu: 0
                property real energy: 0
                signal beat()
            }
        }
        Timer { interval: 180; running: true; onTriggered: { try { test.runChecks(); } catch (e) { console.error(e.stack); Qt.quit(); } } }
        TestCase {
            id: test
            when: false
            function get(name) {
                const child = findChild(win.contentItem,name);
                if (!child) console.log("Not found", name);
                verify(!!child,name);
                return child;
            }
            function click(name) {
                console.log(name);
                const button = get(name);
                tryVerify(() => button.visible && button.enabled && button.width > 0);
                wait(40);  // Allow Qt Quick Layouts to place newly created buttons.
                mouseClick(button);
            }
            function capture(name) {
                const dir = Quickshell.env("HOSHIRA_TEST_SHOTS");
                if (!dir) return;
                wait(160);
                let ok=false;
                win.contentItem.grabToImage(result => {ok=result.saveToFile(dir+"/"+name+".png");});
                tryVerify(() => ok);
            }
            function waitForIsland(endpoint) {
                // QtTest's numeric tryCompare is fuzzy. The dashboard accepts
                // input only on the final frame, when progress is exactly 1.
                tryVerify(() => island.progress === endpoint);
            }
            function checkActivities() {
                const phase = get("activityPhase");
                const value = get("activityValue");
                mouseMove(win.contentItem, 4, 4);
                testWeather.forecast = {temperature:0, summary:"Ясно"};
                recordingFixture.recording = true;
                island.packageProgress = {phase:"download", current:64, total:100, percent:true, name:"linux-cachyos"};
                wait(4100);
                const compactWidth = island.width;
                verify(compactWidth > 352 && compactWidth <= 448);
                compare(get("activityPhase").truncated, false);
                compare(phase.text, "OpenCode");
                const info = get("compactInfo");
                tryCompare(info, "visible", true, 2200);
                verify(!info.forecast && !get("islandActivity").visible);
                tryCompare(info, "text", "0° · Ясно", 6200);
                compare(island.width, compactWidth);
                capture("live-weather");
                tryCompare(phase,"text","Запись",6200);
                compare(get("islandClock").text, "19:08");
                verify(value.text.startsWith("00:") && !phase.truncated);
                compare(island.width, compactWidth);
                capture("live-compact");
                mouseMove(island, 140, 18);
                island.expanded = true;
                waitForIsland(1);
                const deck = get("activityDeck");
                const weather = get("dashboardWeather");
                const player = get("musicCard");
                verify(deck.visible && weather.visible);
                compare(deck.columns, 2);
                compare(deck.count, 3);
                const record = get("activityTile:record");
                const update = get("activityTile:update");
                compare(findChild(record, "activityTitle").text, "Запись экрана");
                compare(findChild(update, "activityCounter").text, "64%");
                const center = item => item.mapToItem(deck, 0, item.height / 2).y;
                const axis = center(get("activityAction"));
                for (const name of ["activityIcon", "activityCopy", "activityCounter"])
                    verify(Math.abs(center(findChild(record, name)) - axis) <= 1, name);
                function scroll(delta, target, index) {
                    const pos = target.mapToItem(win.contentItem, target.width / 2, target.height / 2);
                    mouseMove(win.contentItem, pos.x, pos.y);
                    tryVerify(() => target.enabled && target.hovered);
                    mouseWheel(win.contentItem, pos.x, pos.y, 0, delta);
                    tryCompare(deck, "firstIndex", index);
                    tryCompare(deck, "moving", false);
                }
                capture("live-record");
                scroll(-120, get("activityAction"), 1);
                compare(findChild(get("activityTile:assistant"), "activityTitle").text, "OpenCode");
                capture("live-deck");
                click("activityPrevious");
                tryCompare(deck, "firstIndex", 0);
                tryCompare(deck, "moving", false);
                click("activityNext");
                tryCompare(deck, "firstIndex", 1);
                tryCompare(deck, "moving", false);
                scroll(120, get("activityAction:assistant"), 0);
                verify(weather.visible);
                const liveCards = deck.live;
                Tokens.prefs = {island:{
                    order:["assistant","update","record","tasks","track","date","weather"],
                    hidden:["weather","date","record"], cycle_seconds:7
                }};
                tryCompare(deck, "count", 2);
                compare(liveCards.keys, ["assistant", "update"]);
                compare(liveCards.rotation, ["assistant", "update"]);
                verify(get("islandStopRecording").visible);
                verify(recordingFixture.recording);
                Tokens.prefs = {};
                tryCompare(deck, "count", 3);
                verify(!get("islandStopRecording").visible);
                island.media.player = {identity:"Плеер", trackTitle:"Полярный свет", trackArtist:"Северный берег",
                    trackArtUrl:Qt.resolvedUrl("assets/music/wave.webp"), length:246, positionSupported:true,
                    canGoNext:true, canGoPrevious:true, canTogglePlaying:true, isPlaying:true};
                island.media.players = [island.media.player];
                island.media.position = 80;
                testWeather.location = {name:"Краснодар"};
                testWeather.forecast = {temperature:5, phase:"dusk", code:2, summary:"Переменная облачность",
                    hours:[{time:"20:00", code:1, night:true, temperature:5},
                           {time:"21:00", code:0, night:true, temperature:4},
                           {time:"22:00", code:0, night:true, temperature:4}]};
                island.packageProgress = null;
                tryCompare(deck, "count", 2);
                verify(get("activityAction:assistant").enabled && get("activityAction").enabled);
                const events = [{title:"Дизайн-ревью", start:"2026-12-28T19:30:00", end:"2026-12-28T20:00:00",
                    link:"https://example.org/meeting"},{title:"Тренировка",start:"2026-12-28T20:30:00", end:"2026-12-28T21:30:00"}];
                island.now = new Date(2026,11,28,19,19,59);
                island.calendarService = {events:events};
                tryCompare(player, "height", 272);
                verify(!get("calendarMeeting").visible && get("dashboardHours").visible);
                const normalWidth = player.width;
                const normalHeight = weather.height;
                island.now = new Date(2026,11,28,19,20);
                tryCompare(island, "height", 457);
                tryCompare(island, "width", 768);
                verify(get("calendarMeeting").visible && get("calendarJoin").visible);
                verify(weather.visible && !get("dashboardHours").visible);
                verify(weather.height < normalHeight && player.width < normalWidth);
                verify(deck.y >= player.height + 12 && deck.y + deck.height <= island.homeView.height);
                capture("live-meeting");
                click("calendarMeeting");
                tryCompare(get("dashboardCalendar"), "opacity", 1);
                verify(get("calendarMonthPage").visible && get("calendarAgendaPage").visible);
                compare(get("calendarAgenda").count, 2);
                capture("live-calendar");
                island.navigateBack();
                tryCompare(get("dashboardCalendar"), "visible", false);
                verify(island.expanded && deck.visible);
                click("calendarWeekDay1");
                tryCompare(get("dashboardCalendar"), "opacity", 1);
                compare(get("calendarAgenda").count, 0);
                click("calendarToday");
                compare(get("calendarAgenda").count, 2);
                click("calendarReturn");
                tryCompare(get("dashboardCalendar"), "visible", false);
                click("calendarWeekTitle");
                tryCompare(get("dashboardCalendar"), "opacity", 1);
                click("calendarReturn");
                tryCompare(get("dashboardCalendar"), "visible", false);
                recordingFixture.recording = false;
                tryCompare(deck, "columns", 1);
                tryVerify(() => findChild(deck, "activityTile:assistant")?.width === deck.width);
                capture("live-opencode");
                service.finish();
                tryVerify(() => !deck.visible && weather.visible);
                tryCompare(island, "height", 385);
                capture("live-reminder");
                island.now = new Date(2026,11,28,20);
                tryCompare(island, "height", 350);
                tryCompare(island, "width", 724);
                verify(!get("calendarMeeting").visible && get("dashboardHours").visible);
                capture("live-dashboard");
                mouseMove(island, 140, 18);
                const playing = island.media.player;
                island.media.player = Object.assign({}, playing, {isPlaying:false});
                verify(!player.compact && get("musicTrackProgress").visible);
                function checkResizing() {
                    if (!island.homeView.resizeTime) return;
                    const toggle = get("cardToggle");
                    const cover = get("musicCover");
                    tryVerify(() => player.expansion > 0.1 && player.expansion < 0.85);
                    verify(player.height > 105 && player.height < 319);
                    verify(cover.visible && toggle.visible && get("musicTrackTitle").visible);
                    const center = toggle.mapToItem(player, toggle.width / 2, 0).x;
                    verify(center > player.width / 2 && center < player.width - 29);
                }
                island.media.dashboardIdle = true;
                checkResizing();
                tryCompare(island, "height", 269);
                tryCompare(player, "height", 105);
                verify(player.compact && get("cardToggle").visible && !get("musicTrackProgress").visible);
                verify(weather.wide && get("dashboardHours").visible);
                capture("live-idle");
                island.now = new Date(2026,11,28,19,20);
                tryCompare(island, "width", 756);
                tryCompare(island.homeView, "meetingReveal", 1);
                tryVerify(() => !weather.wide && get("calendarMeeting").visible);
                const event = get("calendarMeeting");
                tryVerify(() => weather.mapToItem(event, weather.width, 0).x < 0);
                capture("live-idle-meeting");
                island.media.player = playing;
                island.media.dashboardIdle = false;
                checkResizing();
                tryCompare(island, "height", 385);
                tryCompare(player, "expansion", 1);
                verify(!player.compact && get("musicTrackProgress").visible);
                Tokens.gamePauseMotion = true;
                island.media.dashboardIdle = true;
                compare(player.height, 105);
                island.media.dashboardIdle = false;
                compare(player.height, 319);
                Tokens.gamePauseMotion = false;
                island.calendarService = null;
                island.media.player = null;
                island.media.players = [];
                testWeather.location = null;
                testWeather.forecast = null;
                mouseMove(win.contentItem, 4, 4);
                island.close();
                waitForIsland(0);
            }
            function checkAlignment(name) {
                const button = get(name);
                const items = button.contentItem.children;
                compare(items.length, 4);
                for (const item of items) {
                    verify(Math.abs(item.y + item.height/2 - button.height/2) <= 0.5);
                    if (item.lineHeight !== undefined) {
                        compare(item.lineHeight, 1);
                        compare(item.verticalAlignment, Text.AlignVCenter);
                    }
                }
            }
            function checkSteps() {
                const shown = name => !!findChild(win.contentItem, name)?.visible;
                tryVerify(() => shown("assistantSteps"));
                const row = service.messages.get(2);
                compare(row.role, "action");
                compare(row.phase, "completed");
                compare(row.steps.count, 2);
                for (const i of [0, 1]) {
                    verify(!shown("assistantStep-" + i));
                    verify(!shown("assistantDetail-" + i));
                }

                checkAlignment("assistantSteps");
                click("assistantSteps");
                tryVerify(() => shown("assistantStep-0") && shown("assistantStep-1"));
                verify(!shown("assistantStep-2"));
                verify(!shown("assistantDetail-0") && !shown("assistantDetail-1"));
                const details = ["Прочитано 42 строки", "Найдено 2 экрана"];
                for (const i of [0, 1]) {
                    const detail = "assistantDetail-" + i;
                    checkAlignment("assistantStep-" + i);
                    click("assistantStep-" + i);
                    tryVerify(() => shown(detail));
                    verify(get(detail).text.includes(details[i]));
                    verify(!shown("assistantDetail-" + (1 - i)));
                    capture("assistant-step-" + i);
                    click("assistantStep-" + i);
                    tryVerify(() => !shown(detail));
                    verify(shown("assistantStep-0") && shown("assistantStep-1"));
                }
                click("assistantSteps");
                tryVerify(() => !shown("assistantStep-0") && !shown("assistantStep-1"));
                compare(service.messages.count, 3);
                compare(service.messages.get(2).steps.count, 2);
            }
            function checkModels() {
                click("assistantModel");
                const list = get("assistantChoices");
                const query = get("assistantChoiceQuery");
                tryCompare(query,"activeFocus",true);
                tryCompare(list,"count",5);
                compare(list.model[0].id,"y");
                compare(list.model[0].group,"Недавние");
                click("assistantPin-x");
                tryVerify(() => service.pinnedModels.includes("x"));
                compare(list.model[0].id,"x");
                compare(list.model[0].group,"Закреплённые");
                compare(list.model[1].id,"y");
                compare(list.model[1].group,"Недавние");
                compare(list.model[2].group,"Остальные модели");
                compare(service.modelId,"y");
                capture("assistant-pinned");
                click("assistantPin-y");
                tryVerify(() => service.pinnedModels.includes("y"));
                compare(list.count,5);
                compare(list.model.filter(r=>r.id==="y").length,1);
                click("assistantPin-y");
                tryVerify(() => !service.pinnedModels.includes("y"));
                query.text = "Model B";
                tryCompare(list,"count",1);
                compare(list.model[0].group,"Недавние");
                query.clear();
                tryCompare(list,"count",5);
                wait(100);
                click("assistantProvider-openai");
                tryCompare(list,"count",12);
                compare(list.model[3].name,"Other 0");
                capture("assistant-providers");
                wait(100);
                click("assistantProvider-openai");
                tryCompare(list,"count",5);
                query.text = "Other 19";
                tryCompare(list,"count",1);
                compare(list.model[0].id,"opencode/19");
                query.clear();
                wait(100);
                click("assistantProvider-openai");
                wait(100);
                list.positionViewAtEnd();
                wait(150);
                click("assistantProvider-opencode");
                tryCompare(list,"count",19);
                list.positionViewAtEnd();
                tryVerify(() => list.atYEnd);
                keyClick(Qt.Key_Escape);
                tryCompare(island,"assistantModal",false);
                click("assistantModel");
                tryCompare(query,"activeFocus",true);
                tryVerify(() => list.atYBeginning);
                compare(list.currentIndex,0);
                keyClick(Qt.Key_Escape);
                tryCompare(island,"assistantModal",false);
            }
            function checkComposer(input) {
                input.forceActiveFocus();
                keyClick(Qt.Key_Tab);
                tryCompare(service,"modeId","build");
                input.insert(0,"@pla");
                tryCompare(get("assistantSuggestions"),"count",1);
                keyClick(Qt.Key_Return);
                tryCompare(service,"modeId","plan");
                compare(input.text,"");

                input.insert(0,"Черновик");
                keyClick(Qt.Key_Up);
                compare(input.text,"Пример");
                keyClick(Qt.Key_Down);
                compare(input.text,"Черновик");
                input.clear();
                input.insert(0,"/");
                tryCompare(get("assistantSuggestions"),"visible",true);
                capture("assistant-slash");
                keyClick(Qt.Key_Escape);
                tryCompare(get("assistantSuggestions"),"visible",false);
                input.insert(1,"mod");
                keyClick(Qt.Key_Tab);
                compare(input.text,"/models ");
                keyClick(Qt.Key_Return);
                tryCompare(get("assistantChoiceQuery"),"activeFocus",true);
                mouseClick(get("assistantChoices").itemAtIndex(0));
                tryCompare(input,"activeFocus",true);

                input.insert(0,"/rev");
                keyClick(Qt.Key_Return);
                compare(input.text,"/review ");
                input.insert(input.length,"@src");
                tryCompare(get("assistantSuggestions"),"count",1);
                keyClick(Qt.Key_Return);
                compare(input.text,"/review @src/assistant.rs ");
                keyClick(Qt.Key_V,Qt.ControlModifier);
                tryCompare(get("assistantAttachments"),"count",2);
                capture("assistant-context");
                click("assistantAttachment-1");
                tryCompare(get("assistantAttachments"),"count",1);
                keyClick(Qt.Key_V,Qt.ControlModifier);
                tryCompare(get("assistantAttachments"),"count",2);
                keyClick(Qt.Key_Return);
                tryCompare(service,"idle",true);
                compare(service.messages.get(3).body,"Проверено");
                compare(get("assistantAttachments").count,0);

                input.insert(0,"!pwd");
                keyClick(Qt.Key_Return);
                tryCompare(service.terminal,"pending",true);
                verify(get("assistantShellPreview").text.includes("pwd"));
                capture("assistant-confirm");
                keyClick(Qt.Key_Escape);
                tryCompare(service.terminal,"pending",false);
                tryCompare(input,"activeFocus",true);
                compare(input.text,"!pwd");
                keyClick(Qt.Key_Return);
                tryCompare(service.terminal,"pending",true);
                click("assistantShellConfirm");
                tryCompare(service,"idle",true);
                compare(service.messages.get(5).body,"/tmp");
                compare(input.text,"");
                tryCompare(input,"activeFocus",true);
                input.insert(0,"Проверка отмены");
                keyClick(Qt.Key_Return);
                tryVerify(() => service.permissions.length === 1);
                keyClick(Qt.Key_Escape);
                tryCompare(service,"idle",true);
                compare(service.permissions.length,0);
                compare(service.output,"second");
            }
            function checkLinks() {
                service.messages.clear();
                service.append("user","Как проверить обновления без установки пакетов?");
                const opening = "## Проверка обновлений\n\nНачни с `hoshira updates status`. Команда читает **локальный кэш** и не обращается к сети.";
                service.append("assistant",opening);
                tryVerify(()=>!!findChild(win.contentItem,"assistantBody-assistant-0"));
                const body = get("assistantBody-assistant-0");
                const user = get("assistantBody-user-0");
                tryVerify(() => body.length > 30 && user.length > 0);
                const links = [];
                const message = get("assistantMarkdown-assistant");
                message.openLink = url => links.push(url);
                const more = "\n\nЧтобы получить свежие данные, выбери источник:\n\n- **Hoshira** — сравнивает текущую версию с веткой `main`.\n- **Система** — проверяет пакеты из репозиториев.\n- **AUR** — выполняет проверку только по явному запросу.\n\nПодробнее в [документации проекта](http://example.com/docs) и на https://archlinux.org/\n\nДля проверки репозиториев выполни `hoshira updates check`. Установка потребует отдельного подтверждения.";
                service.append("assistant",more);
                tryVerify(()=>body.length > 300);
                compare(service.messages.get(1).body,opening+more);
                const plain = body.getText(0,body.length);
                const at = label => body.positionToRectangle(plain.indexOf(label)+2);
                const markdown = at("документации");
                const direct = at("https://");
                compare(body.linkAt(markdown.x,markdown.y+6),"http://example.com/docs");
                compare(body.linkAt(direct.x,direct.y+6),"https://archlinux.org/");
                verify(!body.text.includes("#0000ff"));
                verify(body.text.includes("background-color:"));
                verify(body.text.includes("font-weight:550"));
                tryVerify(()=>body.contentWidth <= body.width + 1);
                capture("assistant-answer");
                mouseMove(body,markdown.x,markdown.y+6);
                tryCompare(body,"overLink",true);
                mouseClick(body,markdown.x,markdown.y+6);
                mouseClick(body,direct.x,direct.y+6);
                mouseDrag(body,markdown.x,markdown.y+6,36,0,Qt.LeftButton);
                tryVerify(()=>body.selectedText.length > 0);
                compare(links.join(","),"http://example.com/docs,https://archlinux.org/");
                const pos = plain.indexOf("локальный");
                body.select(pos,pos+13);
                compare(body.selectedText,"локальный кэш");
                compare(body.selectionColor,Tokens.accent);
                compare(body.selectedTextColor,Tokens.accentInk);
                compare(user.selectionColor,Tokens.accentInk);
                compare(user.selectedTextColor,Tokens.accent);
                capture("assistant-selection");
                body.deselect();
                const prefs = Tokens.prefs;
                Tokens.prefs = {theme:"dark",accent:"#0000ff"};
                verify((Tokens.brightness(message.linkInk)+0.05)/(Tokens.brightness(Tokens.panel)+0.05) >= 4.5);
                Tokens.prefs = {theme:"light"};
                verify((Tokens.brightness(Tokens.panel)+0.05)/(Tokens.brightness(message.linkInk)+0.05) >= 4.5);
                wait(60);
                verify(!body.text.includes("#0000ff"));
                compare(body.selectionColor,Tokens.accent);
                capture("assistant-answer-light");
                Tokens.prefs = prefs;
                service.append("assistant","\n\n[Локальный](file:///etc/test) [Сценарий](javascript:example) [Пароль](https://name:password@example.org)\n\n" + "x".repeat(400));
                tryVerify(()=>body.length > 800);
                for (const name of ["Локальный","Сценарий","Пароль"]) {
                    const index=body.getText(0,body.length).indexOf(name);
                    verify(index >= 0);
                    const rect=body.positionToRectangle(index+1);
                    verify(!body.linkAt(rect.x,rect.y+6));
                }
                tryVerify(()=>body.contentWidth <= body.width + 1);
                compare(links.length,2);
                service.messages.clear();
            }
            function checkMarkdown(input) {
                click("assistantNew");
                tryCompare(service,"sessionId","second");
                input.forceActiveFocus();
                input.insert(0,"**Покажи** пример для `count`");
                keyClick(Qt.Key_Return);
                tryCompare(service,"idle",true);
                tryCompare(service.messages,"count",2);
                tryVerify(() => !!findChild(win.contentItem,"assistantBody-assistant-2"));
                const user = get("assistantBody-user-0");
                compare(user.textFormat,TextEdit.RichText);
                tryVerify(() => user.getText(0,user.length) === "Покажи пример для count");
                compare(get("assistantBody-assistant-0").textFormat,TextEdit.RichText);
                const html = get("assistantBody-assistant-2");
                tryVerify(() => html.getText(0,html.length) === "<b>HTML</b> и !рисунок");
                const code = get("assistantBody-assistant-1");
                compare(code.textFormat,TextEdit.PlainText);
                tryVerify(() => code.contentWidth <= code.width + 1);
                capture("assistant-markdown");
                click("assistantCopy-assistant-1");
                tryCompare(Quickshell,"clipboardText","if count < 10 { return count; }\n// " + "x".repeat(110));
            }
            function runChecks() {
                verify(!service.running);
                service.toggle();
                compare(service.output,"second");
                tryCompare(service,"idle",true);
                waitForIsland(1);
                let input = get("assistantPrompt");
                tryCompare(input,"activeFocus",true);
                const clock = get("assistantClock");
                verify(Math.abs(clock.mapToItem(win.contentItem,clock.width/2,0).x-win.width/2) <= 1);
                verify(!input.placeholderText.includes("/"));
                capture("assistant-empty");
                checkLinks();
                input.forceActiveFocus();
                click("assistantMode");
                tryCompare(island,"assistantModal",true);
                wait(150);
                mouseClick(get("assistantChoices").itemAtIndex(1));
                tryCompare(service,"modeId","build");
                click("assistantModel");
                wait(150);
                mouseClick(get("assistantChoices").itemAtIndex(1));
                tryCompare(service,"modelId","y");
                checkModels();
                input.text="Почему при смене монитора пропадают виджеты?";
                input.forceActiveFocus();
                keyClick(Qt.Key_Return);
                tryVerify(()=>service.permissions.length===1);
                compare(service.messages.count,3);
                verify(service.messages.get(1).body.includes("Можно"));
                compare(service.messages.get(2).phase,"completed");
                compare(input.text,"");
                capture("assistant-permission");
                verify(!island.needsDecision);
                service.close();
                waitForIsland(0);
                tryCompare(island,"needsDecision",true);
                compare(service.permissions.length,1);
                verify(!island.generating);
                const badge = get("activityPhase");
                verify(badge.visible && !badge.text.includes("WidgetWindow"));
                service.returnTo("absent");
                compare(service.output,"");
                mouseClick(badge);
                tryCompare(service,"output","second");
                waitForIsland(1);
                compare(service.permissions.length,1);
                input = get("assistantPrompt");
                click("assistantPermission-no");
                tryCompare(service,"idle",true);
                checkSteps();
                capture("assistant-messages");
                service.answering = true;
                service.close();
                waitForIsland(0);
                tryCompare(get("activityPhase"),"text","OpenCode");
                verify(island.generating && get("islandActivity").visible);
                apps.link.setOption("opencode_activity", false);
                tryVerify(() => !island.generating && service.answering);
                apps.link.setOption("opencode_activity", true);
                tryVerify(() => island.generating);
                checkActivities();
                verify(!island.generating);
                service.toggle();
                waitForIsland(1);
                input = get("assistantPrompt");
                input.text="Черновик";
                service.toggle();
                waitForIsland(0);
                service.toggle();
                waitForIsland(1);
                tryCompare(get("assistantPrompt"),"text","Черновик");
                compare(service.messages.count,3);
                click("assistantSend");
                tryVerify(()=>service.permissions.length===1);
                click("assistantSend");
                tryCompare(service,"idle",true);
                compare(service.permissions.length,0);
                apps.link.setOption("opencode_model", "openai/0");
                compare(service.modelId, "y");
                click("assistantNew");
                tryCompare(service,"sessionId","second");
                tryCompare(service,"modelId","openai/0");
                compare(service.messages.count,0);
                click("assistantHistory");
                wait(150);
                const historyList = get("assistantChoices");
                tryCompare(historyList,"count",2);
                compare(historyList.itemAtIndex(0).modelData.id,"saved");
                click("assistantMore-old");
                wait(110);
                click("assistantPin-old");
                wait(150);
                compare(historyList.itemAtIndex(0).modelData.id,"old");
                capture("assistant-history");
                click("assistantMore-old");
                wait(110);
                capture("assistant-actions");
                click("assistantDelete-old");
                click("assistantDeleteCancel");
                compare(service.sessions.length,2);
                click("assistantMore-old");
                wait(110);
                capture("assistant-actions");
                click("assistantDelete-old");
                click("assistantDeleteConfirm");
                tryVerify(()=>service.sessions.length===1 && service.pinnedSessions.length===0);
                wait(150);
                click("assistantHistory");
                wait(150);
                mouseClick(get("assistantChoices").itemAtIndex(0));
                tryCompare(service,"sessionId","saved");
                compare(service.modelId, "x");
                apps.link.setOption("opencode_model", "not-available");
                compare(service.messages.get(0).body,"Пример");
                compare(service.messages.get(1).body,"Ответ");
                compare(service.directory,"/tmp");
                checkComposer(get("assistantPrompt"));
                checkMarkdown(get("assistantPrompt"));
                compare(service.modelId, "x");
                win.width=416;
                wait(240);
                capture("assistant-narrow");
                const narrow = get("assistantPrompt");
                narrow.forceActiveFocus();
                narrow.insert(0,"/");
                capture("assistant-menusmall");
                keyClick(Qt.Key_Escape);
                narrow.clear();
                narrow.insert(0,"disconnect");
                keyClick(Qt.Key_Return);
                tryCompare(service,"running",false);
                tryCompare(service,"draft","disconnect");
                click("assistantReconnect");
                tryCompare(service,"sessionId","second");
                compare(service.messages.count,320);
                verify(service.messages.get(319).body.endsWith("```"));
                compare(service.draft,"disconnect");
                narrow.clear();
                click("assistantFolder");
                tryCompare(island,"assistantModal",true);
                tryCompare(get("pathPickerTitle"), "text", "Папка проекта");
                capture("assistant-folder");
                apps.output="second";
                compare(service.output,"");
                console.log("ASSISTANT_UI_PASS");
                Qt.quit();
            }
        }
    }
}
