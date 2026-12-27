import QtQuick
import QtTest
import Quickshell
import "services"

ShellRoot {
    QtObject {
        id: source
        property bool selected: true
        property bool connected: true
        property var current: null
        property var pending: []
        property int count: 0
        property var snapshot: ({})
        signal received(string command, var reply)
        function track(id, auto) {
            snapshot = {trackId:id, authenticated:true, preferences:{showBarLyrics:auto},
                title:"Example", artist:"Demo", duration:100};
        }
        function send(request) {
            if (request.command !== "lyrics") Qt.exit(2);
            ++count;
            received("lyrics",{trackId:snapshot.trackId, synced:snapshot.trackId === "1",
                loading:count === 1, lines:[{time:3,text:"Primary"}]});
        }
    }
    YandexLyrics { id: captions; service: source; allowExternal: false }
    Timer { interval: 60; running: true; onTriggered: test.runChecks() }
    TestCase {
        id: test
        when: false
        function runChecks() {
            source.track("1", false);
            wait(400);
            compare(source.count, 0);
            source.track("1", true);
            tryVerify(() => captions.lines.length === 1);
            compare(captions.lines[0].text, "Primary");
            compare(source.count, 2);
            source.track("2", true);
            tryCompare(source, "count", 3);
            compare(captions.lines.length, 0);
            captions.allowExternal = true;
            tryVerify(() => captions.lines.length === 1);
            compare(captions.lines[0].text, "Secondary");
            source.received("lyrics",{trackId:"1",synced:true,lines:[{time:4,text:"Old"}]});
            compare(captions.lines[0].text, "Secondary");
            source.snapshot = Object.assign({}, source.snapshot, {lyrics:{trackId:"2",synced:true,lines:[{time:1,text:"New"}]}});
            compare(captions.lines[0].text, "New");
            source.selected = false;
            wait(100);
            verify(!captions.request);
            console.log("CAPTIONS_PASS");
            Qt.quit();
        }
    }
}
