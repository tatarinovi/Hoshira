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
            timeText: "19:08"
            now: new Date()
            errorMessage: ""
            availableWidth: win.width-16
            availableHeight: win.height-28
            compactLimit: 352
            outputName: "second"
            assistant: service
            asking: service.output === outputName
            launcher: apps
            searching: false
            shelf: testShelf
            weather: testWeather
            media: QtObject {
                property bool controlsVisible: false
                property bool playing: false
                property bool monitoring: false
                property string currentLine: ""
                property real lineProgress: 0
                property real cpu: 0
                property real energy: 0
                signal beat()
            }
        }
        Timer { interval: 180; running: true; onTriggered: test.runChecks() }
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
                const dir = Quickshell.env("SORAE_TEST_SHOTS");
                if (!dir) return;
                wait(160);
                let ok=false;
                win.contentItem.grabToImage(result => {ok=result.saveToFile(dir+"/"+name+".png");});
                tryVerify(() => ok);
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

                click("assistantSteps");
                tryVerify(() => shown("assistantStep-0") && shown("assistantStep-1"));
                verify(!shown("assistantStep-2"));
                verify(!shown("assistantDetail-0") && !shown("assistantDetail-1"));
                const details = ["Прочитано 42 строки", "Найдено 2 экрана"];
                for (const i of [0, 1]) {
                    const detail = "assistantDetail-" + i;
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
                compare(user.textFormat,TextEdit.MarkdownText);
                compare(user.getText(0,user.length),"Покажи пример для count");
                compare(get("assistantBody-assistant-0").textFormat,TextEdit.MarkdownText);
                const html = get("assistantBody-assistant-2");
                compare(html.getText(0,html.length),"<b>HTML</b> и !рисунок");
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
                tryCompare(island,"progress",1);
                let input = get("assistantPrompt");
                tryCompare(input,"activeFocus",true);
                const clock = get("assistantClock");
                verify(Math.abs(clock.mapToItem(win.contentItem,clock.width/2,0).x-win.width/2) <= 1);
                verify(!input.placeholderText.includes("/"));
                capture("assistant-empty");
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
                tryCompare(island,"progress",0);
                tryCompare(island,"needsDecision",true);
                compare(service.permissions.length,1);
                verify(!island.generating);
                const badge = get("assistantDecision");
                verify(badge.visible && !badge.text.includes("WidgetWindow"));
                service.returnTo("absent");
                compare(service.output,"");
                mouseClick(badge);
                tryCompare(service,"output","second");
                tryCompare(island,"progress",1);
                compare(service.permissions.length,1);
                input = get("assistantPrompt");
                click("assistantPermission-no");
                tryCompare(service,"idle",true);
                checkSteps();
                capture("assistant-messages");
                service.answering = true;
                service.close();
                tryCompare(island,"progress",0);
                tryCompare(get("assistantGenerating"),"visible",true);
                service.finish();
                verify(!island.generating);
                service.toggle();
                tryCompare(island,"progress",1);
                input = get("assistantPrompt");
                input.text="Черновик";
                service.toggle();
                tryCompare(island,"progress",0);
                service.toggle();
                tryCompare(island,"progress",1);
                tryCompare(get("assistantPrompt"),"text","Черновик");
                compare(service.messages.count,3);
                click("assistantSend");
                tryVerify(()=>service.permissions.length===1);
                click("assistantSend");
                tryCompare(service,"idle",true);
                compare(service.permissions.length,0);
                click("assistantNew");
                tryCompare(service,"sessionId","second");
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
                compare(service.messages.get(0).body,"Пример");
                compare(service.messages.get(1).body,"Ответ");
                compare(service.directory,"/tmp");
                checkComposer(get("assistantPrompt"));
                checkMarkdown(get("assistantPrompt"));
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
                capture("assistant-folder");
                apps.output="second";
                compare(service.output,"");
                console.log("ASSISTANT_UI_PASS");
                Qt.quit();
            }
        }
    }
}
