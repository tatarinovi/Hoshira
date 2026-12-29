pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "services"
import "services/audio"
import "modules/desktop"

ShellRoot {
    CoreLink { id: core }
    Notices { id: inbox; link: core; bannerOutput: "DP-1" }
    Binding { target: AudioHistory; property: "executable"; value: Quickshell.env("HOSHIRA_TEST_BINARY") }
    Window {
        id: win
        visible: true
        width: 800; height: 220
        Row {
            Repeater {
                id: monitors
                model: ["DP-1", "DP-2"]
                Item {
                    required property string modelData
                    id: monitor
                    width: 400; height: 220
                    WidgetBoard {
                        anchors.fill: parent
                        outputName: monitor.modelData
                        clock: ({date: new Date()})
                        weather: ({})
                        media: ({player:null, pauseVisualizers:core.gamePauseVisualizers, coreLink:core})
                        items: [{kind:"visualizer", x:0, y:0, width:320, height:200, visualizer_style:"bars", opacity:80}]
                    }
                }
            }
        }
        Timer { interval: 100; running: true; onTriggered: { try { test.exercise(); } catch(e) { console.error(e.stack); Qt.exit(1); } } }
        TestCase {
            id: test
            when: false
            function check(left, right) {
                tryCompare(AudioHistory, "viewers", Number(left) + Number(right));
                for (let i=0;i<2;i++) {
                    const card=findChild(monitors.itemAt(i),"desktopCard-0");
                    compare(card.paused, !(i ? right : left));
                    tryVerify(() => !!findChild(card, "audioVisualizer") === (i ? right : left));
                }
            }
            function exercise() {
                check(true,true);
                core.preferences={game_mode:"auto",game_scope:"game",game_pause_sound:false};
                core.gameOutputs=["DP-2"];
                core.gameActive=true;
                check(true,false);
                verify(!inbox.gameSuppressBanners && !core.gameMute);
                inbox.banners=[{key:"low",critical:false},{key:"high",critical:true}];
                inbox.bannerOutput="DP-2";
                verify(inbox.gameSuppressBanners);
                compare(inbox.banners.length,1);
                compare(inbox.banners[0].key,"high");
                core.preferences={game_mode:"auto",game_scope:"game",game_pause_notifications:false,game_pause_sound:true};
                verify(!inbox.gameSuppressBanners && core.gameMute);
                core.gameOutputs=["DP-1"];
                check(false,true);
                core.gameOutputs=["DP-1","DP-2"];
                check(false,false);
                core.gameOutputs=["DP-2"];
                check(true,false);
                core.preferences={game_mode:"auto",game_scope:"all"};
                check(false,false);
                core.preferences={game_mode:"on",game_scope:"game"};
                core.gameOutputs=[];
                check(false,false);
                core.gameActive=false;
                check(true,true);
                verify(!inbox.gameSuppressBanners && !core.gameMute);
                console.log("GAME_OUTPUTS_PASS");
                Qt.quit();
            }
        }
    }
}
