pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "modules"
import "modules/desktop"
import "services"

ShellRoot {
    Window {
        id: win
        width: 1280
        height: 720
        visible: true
        property int phase: -2
        property var preferences: ({})
        function setOption(key:string, value:var):void {
            if (key !== "wall_layers") Qt.exit(2);
            preferences = ({wall_layers:value});
        }
        WallLayers { id: job; path: win.phase === -1 ? "/missing" : ""; link: win }
        Wallpaper { id: base; anchors.fill: parent; path: ""; radius: 0 }
        WidgetBoard {
            id: board
            anchors.fill: parent
            anchors.margins: 16
            anchors.topMargin: 72
            anchors.bottomMargin: 72
            foreground: job.front
            items: win.phase >= 8 && win.phase < 12
                ? [{kind:"note",width:440,height:260,x:742,y:761,opacity:100,text:"Test",behind_object: win.phase < 10}]
                : [{kind:"clock",width:440,height:260,x:742,y:761,opacity:0,show_seconds:false,show_weekday:false,show_date:false}]
            clock: ({date:new Date(2026,10,30,15,36,27),showSeconds:false,twelveHour:false,formatTime:function(s){return "15:36"}})
            weather: ({})
            media: ({})
        }
        Loader {
            anchors.fill: parent
            active: win.phase >= 2 && win.phase < 6
            sourceComponent: WeatherVeil { kind: ["snow","rain","sakura","fireflies"][win.phase-2] ?? "snow" }
        }
        Timer {
            interval: 350; running: true; repeat: true
            onTriggered: {
                if (job.failed) Qt.exit(3);
                if (win.phase === -2) { job.start(true); ++win.phase; return; }
                if (win.phase === -1) {
                    if (job.busy) return;
                    if (job.token || job.front.toString()) Qt.exit(6);
                    ++win.phase;
                    return;
                }
                if (win.phase === 0) { job.start(true); ++win.phase; return; }
                if (win.phase === 1) {
                    if (!job.front.toString()) return;
                    ++win.phase;
                    return;
                }
                if (win.phase < 6) { ++win.phase; return; }
                if (win.phase === 6) {
                    ++win.phase;
                    win.contentItem.grabToImage(r => {
                        if (!r.saveToFile(Quickshell.env("HOME")+"/layers.png")) Qt.exit(4);
                        ++win.phase;
                    });
                } else if (win.phase === 8) {
                    ++win.phase;
                    win.contentItem.grabToImage(r => {
                        if (!r.saveToFile(Quickshell.env("HOME")+"/note-back.png")) Qt.exit(7);
                        ++win.phase;
                    });
                } else if (win.phase === 10) {
                    ++win.phase;
                    win.contentItem.grabToImage(r => {
                        if (!r.saveToFile(Quickshell.env("HOME")+"/note-front.png")) Qt.exit(8);
                        job.save("");
                        ++win.phase;
                    });
                } else if (win.phase === 12) {
                    if (job.front.toString()) Qt.exit(5);
                    ++win.phase;
                    win.contentItem.grabToImage(r => Qt.exit(r.saveToFile(Quickshell.env("HOME")+"/plain.png") ? 0 : 9));
                }
            }
        }
    }
}
