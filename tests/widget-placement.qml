pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/desktop"
import "modules/desktop/Board.js" as Board

ShellRoot {
    Window {
        visible: true
        width: 800; height: 400
        WidgetCoverage {
            id: grid
            source: Qt.resolvedUrl("cutout.svg")
            viewportWidth: 800
            viewportHeight: 400
        }
        Timer {
            running: true
            interval: 180
            onTriggered: {
                try { test.check(); }
                catch (e) { console.error(e.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function check() {
                tryVerify(() => grid.map !== null);
                const map = grid.map;
                const mean = m => m.sums[m.sums.length-1]/(m.cols*m.rows);
                verify(Math.abs(mean(map)-.25)<.02, "area "+mean(map));
                const card = {kind:"clock",width:220,height:112,x:0,y:0};
                const point = Board.suggest(card,[],768,256,map,16,72);
                verify(!!point);
                const x = Board.position(point.x,548)+16, y = Board.position(point.y,144)+72;
                verify(x>=200 && x+220<=600);
                verify(y+112>200 && y+80<200);
                const blocked = {kind:"note",width:768,height:256,x:0,y:0};
                compare(Board.suggest(card,[blocked],768,256,map,16,72),null);
                blocked.hidden = true;
                compare(Board.suggest(card,[blocked],768,256,map,16,72),point);
                const note = Object.assign({},card,{kind:"note",behind_object:true});
                const clear = Board.suggest(note,[],768,256,map,16,72);
                verify(Board.position(clear.y,144)+72+112<=201);
                compare(Board.preset(card,1,768,256),{width:360,height:128});
                compare(Board.preset({kind:"music",face:"poster"},2,1920,1080),{width:340,height:404});
                compare(Board.preset({kind:"visualizer",full_width:true},0,768,256),{height:112});
                compare(Board.preset({kind:"visualizer",visualizer_style:"frame"},2,768,256),null);
                compare(Board.preset({kind:"music",face:"strip"},"auto",3840,2160).width,720);
                card.locked=true;
                compare(Board.suggest(card,[],768,256,map,16,72),null);
                compare(Board.preset(card,0,768,256),null);
                grid.viewportWidth = 400;
                tryVerify(() => !!grid.map && grid.map.rows === grid.map.cols);
                verify(Math.abs(mean(grid.map)-.5)<.02);
                grid.source = "";
                compare(grid.map,null);
                console.log("PLACEMENT_PASS");
                Qt.quit();
            }
        }
    }
}
