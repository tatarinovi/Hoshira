pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "design"
import "services"
import "services/island"
import "modules/island"
import "modules/desktop"

ShellRoot {
    QtObject {
        id: fixturePlayer
        property bool isPlaying: true
        property real position: 0
        property bool positionSupported: true
        property int length: 120
        property string trackTitle: "Тест"
        property bool canTogglePlaying: true
        property bool canGoPrevious: true
        property bool canGoNext: true
        property var metadata: ({"xesam:asText":"[00:00.00]Один\n[00:20.00]Два\n[00:40.00]Три"})
    }
    IslandMedia {
        id: shared
        active: true
        motionActive: false
        players: [fixturePlayer]
        property int ticks: 0
        onLineProgressChanged: ++ticks
    }
    QtObject {
        id: source
        property bool selected: false
        property bool connected: true
        property var snapshot: ({authenticated:true, trackId:"1", preferences:{showBarLyrics:true}})
        property var pending: []
        property int queries: 0
        signal received(string command, var reply)
        function send(request) {
            queries++;
            received(request.command, {trackId:"1", synced:true, lines:[{time:1,text:"Строка"}]});
        }
    }
    YandexLyrics { id: lyrics; service: source; allowExternal: false; enabled: shared.captionsEnabled }
    Window {
        visible: true
        width: 640; height: 360
        CompactLine { id: first; media: shared; visible: false; width: 300; height: 40; pixelSize: 16 }
        Loader {
            id: second
            active: false
            sourceComponent: CompactLine { media: shared; width: 300; height: 40; pixelSize: 16 }
        }
        CompactMediaControls { id: controls; showing: false; player: shared.player; position: shared.position }
        WidgetFace {
            id: widget
            width: 300; height: 150
            spec: ({kind:"note", opacity:70})
            weather: null
            clock: ({date:new Date()})
            media: shared
        }
        Timer {
            interval: 80; running: true
            onTriggered: {
                try { test.check(); }
                catch (error) { console.error(error.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function buttons(item) {
                if (item instanceof ActionButton) return [item];
                return item.children.reduce((all, child) => all.concat(buttons(child)), []);
            }
            function still() {
                shared.ticks = 0;
                wait(180);
                compare(shared.ticks, 0);
            }
            function check() {
                Tokens.prefs = {island:{hidden:["track"]}};
                source.selected = true;
                wait(360);
                compare(source.queries, 0);
                compare(shared.timedLines.length, 0);
                compare(buttons(widget).length, 0);
                const canvas = findChild(controls, "compactMediaProgress");
                let paints = 0;
                canvas.paint.connect(() => ++paints);
                for (let n=1; n<=7; ++n) { fixturePlayer.position = n; wait(30); }
                compare(paints, 0);
                Tokens.prefs = {};
                tryCompare(source, "queries", 1);
                tryCompare(shared, "currentLine", "Один");
                still();
                controls.showing = true;
                tryVerify(() => paints > 0 && canvas.amount > 0);
                const line = findChild(controls, "attachedMediaProgress");
                verify(!line.visible);
                controls.joinedEdge = 1;
                verify(!canvas.visible && line.visible);
                compare(line.x, -controls.flare);
                compare(line.width, controls.width + 2 * controls.flare);
                verify(!line.flipped);
                fixturePlayer.position = 60;
                tryVerify(() => Math.abs(line.amount - line.lengthPx / 2) <= .25);
                fixturePlayer.position = 120;
                tryVerify(() => Math.abs(line.amount - line.lengthPx) <= .25);
                controls.joinedEdge = -1;
                verify(line.flipped);
                fixturePlayer.position = 7;
                controls.joinedEdge = 0;
                verify(canvas.visible && !line.visible);
                first.visible = true;
                tryVerify(() => shared.ticks > 2 && first.content === "Один");
                second.active = true;
                tryCompare(shared, "captionViewers", 2);
                first.visible = false;
                tryCompare(shared, "captionViewers", 1);
                shared.ticks = 0;
                tryVerify(() => shared.ticks > 2);
                second.active = false;
                tryCompare(shared, "captionViewers", 0);
                fixturePlayer.position = 25;
                still();
                first.visible = true;
                tryCompare(first, "content", "Два");
                verify(shared.lineProgress > 0.26 && shared.lineProgress < 0.4);
                first.visible = false;
                shared.active = false;
                widget.spec = {kind:"scene",face:"lyrics",opacity:60};
                tryCompare(shared, "sceneViewers", 1);
                tryCompare(shared, "lineMode", "static");
                const scene = findChild(widget, "desktopMusicScene");
                tryCompare(scene, "lyric", "Два");
                tryCompare(scene, "nextLyric", "Три");
                fixturePlayer.position = 42;
                tryCompare(scene, "lyric", "Три");
                still();
                widget.visible = false;
                tryCompare(shared, "sceneViewers", 0);
                tryCompare(shared, "captionsEnabled", false);
                widget.visible = true;
                tryCompare(shared, "sceneViewers", 1);
                widget.spec = {kind:"scene",face:"city",opacity:60};
                tryCompare(shared, "sceneViewers", 0);
                shared.active = true;
                first.visible = true;
                const date = findChild(widget, "widgetMain");
                widget.spec = {kind:"calendar", opacity:70};
                widget.clock = {date:new Date(2025,7,12)};
                tryCompare(date, "text", "12");
                widget.visible = false;
                widget.clock = {date:new Date(2025,7,15)};
                compare(date.text, "");
                widget.visible = true;
                tryCompare(date, "text", "15");
                widget.spec = {kind:"music", opacity:70};
                tryVerify(() => buttons(widget).length === 3);
                const toggle = buttons(widget)[1];
                compare(toggle.leadingGlyph, "pause");
                fixturePlayer.isPlaying = false;
                still();
                verify(toggle === buttons(widget)[1]);
                compare(toggle.leadingGlyph, "play");
                widget.visible = false;
                tryVerify(() => !buttons(widget).length);
                widget.visible = true;
                tryVerify(() => buttons(widget).length === 3);
                fixturePlayer.isPlaying = true;
                tryVerify(() => shared.ticks > 2);
                Tokens.prefs = {motion:0};
                fixturePlayer.position = 39.25;
                still();
                tryCompare(first, "content", "Три");
                still();
                Tokens.prefs = {};
                tryVerify(() => shared.ticks > 2);
                console.log("MEDIA_IDLE_PASS");
            }
        }
    }
}
