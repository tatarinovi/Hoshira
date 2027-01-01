pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "modules/desktop"
import "services/audio"

ShellRoot {
    Window {
        id: win
        visible: true
        width: 1280
        height: 720
        color: "#152131"
        readonly property var styles: ["curtain","bars","split","dots","segments","wave","ribbon","line","frame","radial","orb","spiral","pixel","aura","mixed"]
        property int step: 0
        readonly property string style: styles[step] || "curtain"
        Component.onCompleted: {
            const bands = [], pcm = [];
            for (let i=0;i<128;i++) {
                bands.push(.35+.23*Math.sin(i/8)+.10*Math.sin(i*.65));
                pcm.push(.6*Math.sin(i*.25));
            }
            AudioHistory.frame = {volume:.52,spectrum:bands,waveform:pcm};
        }
        Rectangle { anchors.fill: parent; color: win.color }
        WidgetBoard {
            anchors.fill: parent
            anchors.margins: 16
            anchors.topMargin: 72
            anchors.bottomMargin: 72
            items: win.style==="mixed" ? [
                {kind:"visualizer",visualizer_style:"curtain",full_width:true,x:500,y:1000,width:640,height:300,opacity:0,gradient:true},
                {kind:"visualizer",visualizer_style:"aura",x:0,y:0,width:640,height:300,opacity:0,gradient:true}
            ] : [{kind:"visualizer",visualizer_style:win.style,full_width:true,x:500,y:1000,width:640,height:300,opacity:0,gradient:true}]
            weather: ({})
            clock: ({date:new Date()})
            media: ({player:null})
        }
        Timer {
            id: shot
            running: true
            interval: 600
            onTriggered: win.contentItem.grabToImage(result => {
                if (!result.saveToFile(Quickshell.env("HOSHIRA_TEST_SHOTS")+"/"+win.style+".png")) Qt.quit();
                else if (++win.step < win.styles.length) shot.start();
                else { console.log("RENDER_PASS"); Qt.quit(); }
            })
        }
    }
}
