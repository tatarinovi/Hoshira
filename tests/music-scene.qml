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
        width: 1000
        height: 464
        visible: true
        color: "#151c26"
        property bool preview: true
        property bool playing: true
        property bool paused: false
        property bool empty: false
        property int clicks: 0
        Grid {
            id: grid
            columns: 2
            spacing: 16
            anchors.centerIn: parent
            Repeater {
                id: cards
                model: ["stage", "turntable", "lyrics", "city"]
                Rectangle {
                    required property int index
                    required property string modelData
                    width: 472
                    height: 204
                    color: "#263343"
                    radius: 16
                    MusicScene {
                        anchors.fill: parent
                        anchors.margins: 14
                        preview: win.preview
                        playing: win.playing
                        pauseVisualizer: win.paused
                        spec: ({kind:"scene", face: parent.modelData, visualizer_style:["wave","bars","pixel","city"][parent.index]})
                        player: win.empty ? null : ({
                            trackTitle:"Северный ветер", trackArtist:"Hoshira",
                            trackArtUrl:String(Qt.resolvedUrl("assets/music/wave.webp")),
                            canTogglePlaying:true, togglePlaying:() => ++win.clicks,
                            canGoPrevious:false, canGoNext:false, positionSupported:true, length:100
                        })
                        progress: 0.42
                        lyric: "Над городом огни"
                        nextLyric: "Мы встречаем рассвет"
                    }
                }
            }
        }
        TestCase {
            id: test
            when: false
            Timer {
                running: true
                interval: 550
                onTriggered: {
                    try { test.runChecks(); }
                    catch (e) { console.error(e.stack); Qt.exit(1); }
                }
            }
            function runChecks() {
                compare(AudioHistory.viewers, 0);
                const stage = cards.itemAt(0).children[0];
                const deck = cards.itemAt(1).children[0];
                const karaoke = cards.itemAt(2).children[0];
                const arm = findChild(deck,"sceneArm");
                verify(arm.rotation > 17);
                compare(findChild(karaoke,"sceneLyric").text,karaoke.lyric);
                compare(findChild(cards.itemAt(3),"sceneSpectrum").style,"city");
                let saved = false;
                win.contentItem.grabToImage(r => saved = r.saveToFile(Quickshell.env("HOME") + "/scenes.png"));
                tryVerify(() => saved);
                win.preview = false;
                tryCompare(AudioHistory, "viewers", 4);
                mouseMove(stage, 40, 40);
                tryVerify(() => !!findChild(stage, "sceneControl-1"));
                mouseClick(findChild(stage,"sceneCover"));
                compare(win.clicks, 1);
                grid.visible = false;
                tryCompare(AudioHistory, "viewers", 0);
                grid.visible = true;
                tryCompare(AudioHistory, "viewers", 4);
                win.playing = false;
                tryCompare(AudioHistory, "viewers", 0);
                tryCompare(findChild(deck,"sceneArm"), "rotation", 2);
                win.playing = true;
                win.paused = true;
                tryCompare(AudioHistory, "viewers", 0);
                Tokens.gamePauseMotion = true;
                win.paused = false;
                tryCompare(AudioHistory, "viewers", 0);
                Tokens.gamePauseMotion = false;
                tryCompare(AudioHistory, "viewers", 4);
                karaoke.lyric = "";
                compare(findChild(karaoke,"sceneLyric").text, karaoke.player.trackTitle);
                win.empty = true;
                tryCompare(AudioHistory, "viewers", 0);
                console.log("MUSIC_SCENE_PASS");
                Qt.exit(0);
            }
        }
    }
}
