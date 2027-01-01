pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "design"
import "services"
import "modules/desktop"
import "modules/desktop/Board.js" as Board

ShellRoot {
    Window {
        id:win
        visible:true
        width:1000;height:700
        CoreLink {id:core}
        ClockSource {id:time;showSeconds:false}
        WeatherService {id:weatherService;city:""}
        WidgetEditor {
            id:editor
            anchors.fill:parent
            link:core;output:"TEST"
            clock:time;weather:weatherService
            media:({player:null,playing:false})
        }
        ActionButton {
            id:button
            anchors.horizontalCenter:parent.horizontalCenter
            text:"Проверка"
            Hint {id:tip;showing:button.hovered;text:"<Hoshira>"}
        }
        WidgetFace {id:sample;visible:false;width:260;height:158;spec:({kind:"clock",opacity:70});clock:time;weather:weatherService;media:editor.media}
        Field {id:input;anchors.right:parent.right;width:190;text:"Тест"}
        Timer {
            interval: 300
            running: true
            onTriggered: {
                try { test.exercise(); }
                catch (error) {
                    console.error("WIDGET_FAIL", error.stack, win.width, win.height, editor.selected);
                    Qt.exit(1);
                }
            }
        }
        TestCase {
            id:test
            when:false
            function clickControl(name) {
                tryVerify(()=>!!findChild(win.contentItem,name));
                const action = findChild(win.contentItem,name);
                tryVerify(()=>action.visible && action.enabled);
                mouseClick(action);
            }
            function checkSnapping() {
                compare(Board.alignAxis(607,100,1920,[400,600],false,false).pos,600);
                compare(Board.alignAxis(607,100,1920,[400,600],true,false).pos,607);
                compare(Board.alignAxis(855,200,1920,[],false,false).pos,860);
                compare(Board.alignAxis(592,0,1920,[400,600],false,true).pos,600);
                compare(Board.alignAxis(990,100,1920,[],false,false).pos,996);
                editor.load();
                editor.add("clock");
                editor.add("calendar");
                wait(70);
                const second = findChild(editor,"desktopCard-1");
                mouseDrag(editor,370,132,-10,8);
                compare(second.x,260);
                compare(second.y,0);
                editor.undo();
                verify(second.x>260);
            }
            function checkLayers() {
                editor.load();
                editor.add("clock");
                editor.add("calendar");
                editor.change(1,{x:0,y:0});
                editor.selected=-1;
                wait(100);
                mouseClick(editor,70,130);
                compare(editor.selected,1);
                clickControl("widgetLayers");
                const popup=findChild(editor,"widgetLayersPopup");
                tryCompare(popup,"opened",true);
                clickControl("widgetLayer-0");
                tryCompare(popup,"opened",false);
                compare(editor.selected,0);
                mouseDrag(editor,70,130,360,40);
                verify(editor.draft[0].x>0);
                compare(editor.draft[1].x,0);
                clickControl("lockPosition");
                const locked=JSON.stringify(editor.current);
                mouseDrag(editor,430,165,90,25);
                compare(JSON.stringify(editor.current),locked);
                mouseDrag(editor,615,260,50,45);
                compare(JSON.stringify(editor.current),locked);
                clickControl("widgetLayers");
                tryCompare(popup,"opened",true);
                clickControl("widgetRaise-0");
                compare(editor.draft[1].kind,"clock");
                verify(editor.draft[1].locked);
                compare(editor.selected,1);
                clickControl("widgetVisibility-1");
                verify(editor.draft[1].hidden);
                verify(editor.draft[1].locked);
                verify(!findChild(editor,"desktopCard-1").visible);
                clickControl("widgetVisibility-1");
                verify(!editor.draft[1].hidden);
                verify(findChild(editor,"desktopCard-1").visible);
                const folder=Quickshell.env("HOSHIRA_TEST_SHOTS");
                if(folder){
                    wait(100);
                    let captured=false;
                    win.contentItem.grabToImage(result=>{captured=result.saveToFile(folder+"/widget-layers.png");});
                    tryVerify(()=>captured);
                }
                keyClick(Qt.Key_Escape);
                tryCompare(popup,"opened",false);
                editor.undo();
                verify(editor.draft[1].hidden);
                editor.undo();
                verify(!editor.draft[1].hidden);
                editor.undo();
                compare(editor.draft[0].kind,"clock");
                editor.redo();
                compare(editor.draft[1].kind,"clock");
                editor.load();
                editor.add("clock");
                editor.add("calendar");
                editor.add("music");
                const board = findChild(editor,"desktopCard-0").parent;
                board.foreground = Qt.resolvedUrl("assets/dusk.png");
                wait(80);
                clickControl("widgetLayers");
                tryCompare(popup,"opened",true);
                compare(popup.order.join(","),"2,1,-1,0");
                waitForRendering(popup.contentItem);
                if (folder) {
                    let captured=false;
                    win.contentItem.grabToImage(result=>{captured=result.saveToFile(folder+"/widget-cutout.png");});
                    tryVerify(()=>captured);
                }
                const drag = (index, rows) => {
                    const grip = findChild(popup.contentItem,"widgetDrag-"+index);
                    tryVerify(()=>grip?.visible && grip.width>=24 && grip.height===44);
                    mouseDrag(grip,12,22,0,44*rows);
                    wait(60);
                };
                drag(2,2);
                compare(editor.current.kind,"music");
                compare(editor.current.behind_object,true);
                compare(editor.selected,1);
                compare(popup.order.join(","),"2,-1,1,0");
                verify(board.depth(1)<board.depth(-1));
                verify(board.depth(2)>board.depth(-1));
                drag(1,-1);
                compare(editor.current.behind_object,false);
                verify(board.depth(1)>board.depth(-1));
                drag(0,-3);
                compare(editor.current.kind,"clock");
                compare(editor.current.behind_object,false);
                compare(editor.selected,2);
                tryCompare(findChild(board,"widgetCutout"),"active",false);
                editor.undo();
                compare(popup.order.join(","),"2,1,-1,0");
                keyClick(Qt.Key_Escape);
                tryCompare(popup,"opened",false);
                board.foreground="";
                editor.load();
                const mixed = [{kind:"visualizer"},{kind:"phone"},{kind:"note"}];
                const moved = Board.moveLayer(mixed,Board.layerOrder(mixed,true),0,2);
                compare(moved.items[2].kind,"visualizer");
                compare(Board.layerOrder(moved.items,true).join(","),"2,1,0,-1");
            }
            function exercise(){
                const prefs = Tokens.prefs;
                Tokens.prefs = Object.assign({}, prefs, {component_style:"expressive"});
                editor.add("clock");
                const card = () => findChild(editor,"desktopCard-0");
                const alpha = editor.current.opacity;
                wait(60);
                clickControl("materialBackground");
                compare(card().color.a, 0);
                compare(editor.current.opacity, alpha);
                editor.add("weather");
                verify(findChild(editor,"desktopCard-1").color.a > 0.99);
                compare(card().color.a, 0);
                editor.selected=0;
                wait(60); // Let the clock options reposition the switch after selection.
                clickControl("materialBackground");
                verify(card().color.a > 0.99);
                editor.undo();
                compare(card().color.a, 0);
                Tokens.prefs = prefs;
                verify(!findChild(editor,"materialBackground").visible);
                verify(Math.abs(card().color.a-alpha/100)<0.01);
                editor.load();
                clickControl("widgetCategory-4");
                wait(60);
                clickControl("desktopEffect-rain");
                compare(editor.effect,"rain");
                editor.undo();
                compare(editor.effect,"");
                clickControl("widgetCategory-5");
                wait(60);
                clickControl("add-graph-cpu");
                compare(editor.current.face,"cpu");
                wait(60);
                clickControl("chooseFace-gpu");
                compare(editor.current.face,"gpu");
                clickControl("widgetStyle");
                wait(60);
                clickControl("style-graph_style-bars");
                const graphIndex = editor.selected;
                compare(editor.current.graph_style,"bars");
                editor.undo();
                editor.selected = graphIndex;
                compare(editor.current.graph_style,undefined);
                editor.redo();
                editor.selected = graphIndex; editor.styling = true; wait(60);
                compare(editor.current.graph_style,"bars");
                findChild(editor,"resetWidgetStyle").click();
                compare(editor.current.graph_style,undefined);
                compare(editor.current.face,"gpu");
                clickControl("widgetStyle");
                clickControl("add-network-");
                tryCompare(core,"performanceClients",2);
                clickControl("widgetCategory-6");
                wait(60);
                clickControl("add-bluetooth-");
                compare(editor.current.kind,"bluetooth");
                compare(editor.category,6);
                wait(60);
                clickControl("add-phone-");
                tryCompare(core.phone,"clients",1);
                editor.load();
                tryCompare(core.phone,"clients",0);
                tryCompare(core,"performanceClients",0);
                clickControl("widgetCategory-2");
                tryVerify(() => !!findChild(editor,"add-music-"));
                tryVerify(() => findChild(editor,"add-music-vinyl")?.x > 0);
                clickControl("add-scene-stage");
                compare(editor.current.width,680);
                compare(editor.current.height,220);
                tryVerify(() => !!findChild(editor,"desktopMusicScene"));
                wait(80);
                clickControl("chooseFace-lyrics");
                compare(editor.current.face,"lyrics");
                verify(!findChild(editor,"visualizer_tab_1").visible);
                clickControl("visualizer_bars");
                compare(editor.current.visualizer_style,"bars");
                clickControl("chooseFace-city");
                tryVerify(() => !findChild(editor,"visualizer_bars"));
                clickControl("chooseFace-turntable");
                compare(editor.current.visualizer_style,"bars");
                editor.load();
                clickControl("widgetCategory-2");
                wait(60);
                clickControl("add-music-vinyl");
                compare(editor.current.face,"vinyl");
                tryVerify(()=>!!findChild(editor,"vinylPlayer"));
                verify(!findChild(editor,"vinylCoverButton").enabled);
                wait(60);
                clickControl("chooseFace-");
                verify(!editor.current.face);
                wait(60);
                clickControl("chooseFace-vinyl");
                compare(editor.current.face,"vinyl");
                editor.load();
                const originalMedia = editor.media;
                let toggles = 0;
                sample.spec = {kind:"music",face:"vinyl",opacity:70};
                sample.visible = true;
                editor.media = {player:{trackTitle:"Record", trackArtist:"Artist", canTogglePlaying:true,
                    canGoPrevious:false, canGoNext:true, togglePlaying:()=>{ toggles++; }},playing:true};
                tryVerify(()=>!!findChild(sample,"vinylControl-1"));
                wait(50);
                compare(findChild(sample,"vinylTitle").text,"Record");
                verify(!findChild(sample,"vinylControl-0").enabled);
                mouseClick(findChild(sample,"vinylControl-1"));
                mouseClick(findChild(sample,"vinylCoverButton"));
                compare(toggles,2);
                sample.visible = false;
                tryVerify(()=>!findChild(sample,"vinylPlayer"));
                sample.spec = {kind:"clock",opacity:70};
                editor.media = originalMedia;
                clickControl("widgetCategory-0");
                tryVerify(() => findChild(editor,"add-clock-stack")?.x > 0);
                clickControl("add-clock-stack");
                compare(editor.current.face,"stack");
                verify(findChild(editor,"widgetInspector").visible);
                editor.undo();
                compare(editor.draft.length,0);
                editor.load();
                const date=findChild(sample,"widgetDate"), day=findChild(sample,"widgetWeekday");
                const smallDate=date.font.pixelSize, smallDay=day.font.pixelSize;
                sample.width=520;sample.height=316;
                verify(date.font.pixelSize>smallDate && day.font.pixelSize>smallDay);
                sample.spec = {kind:"calendar",opacity:70};
                compare(day.text, "");
                sample.visible = true;
                const month = sample.locale.standaloneMonthName(sample.clock.date.getMonth());
                compare(day.text, month.charAt(0).toUpperCase() + month.slice(1) + " " + sample.clock.date.getFullYear());
                sample.spec = {kind:"weather",opacity:70};
                verify(sample.cityMissing);
                sample.spec = {kind:"weather",face:"forecast",opacity:70};
                verify(!sample.customFace);
                verify(sample.cityMissing);
                verify(findChild(sample,"widgetChooseCity").visible);
                sample.editing = true;
                tryVerify(() => !findChild(sample,"widgetChooseCity"));
                sample.visible = false;
                editor.add("clock");
                wait(75);
                for (const style of ["stack", "arc", "digits", "outline", "day", "analog"]) {
                    clickControl("chooseFace-" + style);
                    compare(editor.current.face, style);
                    tryVerify(() => !!findChild(editor, style + "Dial"));
                    verify(!findChild(editor, "widgetMain").visible);
                    if (style === "day") {
                        const dial = findChild(findChild(editor, "widgetMain").parent.parent, "dayDial");
                        verify(!!dial);
                        const heading = findChild(dial, "clockDayHeading");
                        verify(heading.text.length > 0);
                        compare(heading.text, heading.text.toUpperCase());
                        clickControl("show_weekday");
                        compare(heading.text, "");
                        clickControl("show_weekday");
                        clickControl("show_seconds");
                        verify(findChild(dial, "clockSecondTicks").visible);
                        clickControl("show_seconds");
                    }
                }
                verify(!findChild(editor, "secondHand").visible);
                clickControl("show_seconds");
                verify(findChild(editor, "secondHand").visible);
                clickControl("show_seconds");
                clickControl("chooseFace-");
                verify(!("face" in editor.current));
                verify(findChild(editor, "widgetMain").visible);
                mouseClick(findChild(editor,"show_date"));
                compare(editor.current.show_date,false);
                mouseClick(findChild(editor,"show_weekday"));
                compare(editor.current.show_weekday,false);
                mouseClick(findChild(editor,"show_seconds"));
                compare(editor.current.show_seconds,true);
                compare(time.showSeconds,false);
                mouseClick(findChild(editor,"show_seconds"));
                compare(editor.current.show_seconds,false);
                mouseClick(editor,55,115,Qt.RightButton);
                const popup=findChild(editor,"widgetActions");
                tryCompare(popup,"opened",true);
                mouseClick(popup.contentItem);
                compare(editor.draft.length,0);
                editor.undo();
                compare(editor.draft[0].show_date,false);
                editor.add("calendar");
                wait(40);
                clickControl("chooseFace-month");
                tryVerify(() => !!findChild(editor, "monthDial"));
                const monthDial = findChild(editor, "monthDial");
                compare(monthDial.today, time.date.getDate());
                compare(monthDial.days, new Date(time.date.getFullYear(), time.date.getMonth()+1, 0).getDate());
                editor.add("weather");
                compare(editor.draft[0].x,0);
                verify(editor.draft[1].x>0);
                mouseDrag(editor,55,115,130,225);
                verify(editor.draft[0].x>0);
                verify(editor.draft[0].y>0);
                editor.undo();
                compare(editor.draft[0].x,0);
                mouseDrag(editor,266,220,72,48);
                verify(editor.draft[0].width>300);
                verify(editor.draft[0].height>180);
                editor.undo();editor.redo();
                verify(editor.draft[0].width>300);
                editor.add("note");
                compare(editor.writing,3);
                keyClick(Qt.Key_Escape);
                compare(editor.writing,-1);
                mouseMove(button,14,15);
                wait(850);
                verify(tip.visible);
                editor.load();
                editor.add("clock","digits");
                wait(60);
                clickControl("widgetStyle");
                wait(60);
                clickControl("style-content_align-right");
                compare(editor.current.content_align,"right");
                compare(findChild(editor,"clockDigits").horizontalAlignment,Text.AlignRight);
                clickControl("widgetStyle");
                editor.resizeOnce(2);
                compare(editor.current.width,540);
                editor.undo();
                compare(editor.draft[0].width,260);
                compare(editor.draft[0].content_align,"right");
                checkSnapping();
                checkLayers();
                editor.add("visualizer");
                wait(150);
                compare(editor.current.visualizer_style,"curtain");
                compare(editor.current.full_width,true);
                const graph = findChild(editor,"audioVisualizer");
                verify(!!graph);
                compare(graph.width,win.width);
                compare(graph.mapToItem(editor,0,graph.height).y,win.height);
                compare(graph.bars,false);
                mouseClick(findChild(editor,"visualizer_bars"));
                compare(editor.current.visualizer_style,"bars");
                compare(graph.bars,true);
                editor.undo();
                compare(graph.bars,false);
                editor.redo();
                compare(graph.bars,true);
                editor.toggleVisibility(0);
                tryVerify(()=>!findChild(editor,"audioVisualizer"));
                editor.undo();
                tryVerify(()=>!!findChild(editor,"audioVisualizer"));
                editor.load();
                editor.add("clock");
                editor.change(0,{show_seconds:true});
                verify(editor.needsSeconds);
                editor.toggleVisibility(0);
                verify(!editor.needsSeconds);
                editor.selected=-1;
                mouseClick(editor,70,130);
                compare(editor.selected,-1);
                editor.add("weather");
                compare(editor.draft[1].x,0);
                compare(editor.draft[1].y,0);
                console.log("WIDGET_PASS");
                Qt.quit();
            }
        }
    }
}
