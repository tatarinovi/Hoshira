pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules/desktop"
import "services/audio"
import "design"

ShellRoot {
    Window {
        id: win
        width: 846
        height: 460
        visible: true
        color: "#151c26"
        property bool preview: true
        property bool playing: true
        property bool hover: false
        property bool empty: false
        property string clicks: ""
        Item {
            id: panel
            anchors.fill: parent
            Repeater {
                id: cards
                model: ["poster", "strip", "card", "card"]
                Rectangle {
                    required property int index
                    required property string modelData
                    x: index ? 350 : 15
                    y: [15,15,142,298][index]
                    width: index ? 480 : 320
                    height: [430,112,141,147][index]
                    color: "#263343"
                    radius: 16
                    MusicPlayer {
                        anchors.fill: parent
                        anchors.margins: 12
                        preview: win.preview
                        playing: win.playing
                        desktopHover: win.hover
                        spec: ({face:parent.modelData, cover:["sharp","disc","cubes","vinyl"][parent.index], visualizer_style:"bars"})
                        player: win.empty ? null : ({
                            trackTitle:"Северный ветер", trackArtist:"Hoshira",
                            trackArtUrl:String(Qt.resolvedUrl("assets/music/wave.webp")),
                            canTogglePlaying:true, togglePlaying:() => win.clicks += "p",
                            canGoPrevious:true, previous:() => win.clicks += "b",
                            canGoNext:true, next:() => win.clicks += "n",
                            positionSupported:true, length:100
                        })
                        progress: 0.42
                    }
                }
            }
        }
        TestCase {
            id: test
            when: false
            Timer {
                running: true
                interval: 600
                onTriggered: {
                    try { test.runChecks(); }
                    catch (e) { console.error(e.stack); Qt.exit(1); }
                }
            }
            function runChecks() {
                compare(AudioHistory.viewers, 0);
                let saved = false;
                win.contentItem.grabToImage(r => saved = r.saveToFile(Quickshell.env("HOME") + "/players.png"));
                tryVerify(() => saved);
                const poster = cards.itemAt(0).children[0];
                win.hover = true;
                win.preview = false;
                tryCompare(AudioHistory, "viewers", 4);
                for (let i = 0; i < 4; ++i) {
                    const card = cards.itemAt(i);
                    verify(!!findChild(card, "playerCover").item);
                    for (let j = 0; j < 3; ++j)
                        mouseClick(findChild(card, "playerControl-" + j));
                }
                compare(win.clicks, "bpnbpnbpnbpn");
                win.hover = false;
                tryVerify(() => !findChild(poster, "playerControl-1").visible);
                panel.visible = false;
                tryCompare(AudioHistory, "viewers", 0);
                panel.visible = true;
                tryCompare(AudioHistory, "viewers", 4);
                win.playing = false;
                tryCompare(AudioHistory, "viewers", 0);
                Tokens.gamePauseMotion = true;
                win.playing = true;
                tryCompare(AudioHistory, "viewers", 0);
                Tokens.gamePauseMotion = false;
                tryCompare(AudioHistory, "viewers", 4);
                win.empty = true;
                tryCompare(AudioHistory, "viewers", 0);
                console.log("MUSIC_PLAYER_PASS");
                Qt.exit(0);
            }
        }
    }
}
