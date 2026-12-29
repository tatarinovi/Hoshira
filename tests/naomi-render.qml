pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "modules/naomi"
import "design"

ShellRoot {
    Window {
        id: win
        visible: true
        width: 1024
        height: 700
        color: "#1e2230"
        readonly property bool video: Quickshell.env("HOSHIRA_NAOMI_VIDEO") === "1"
        readonly property string dir: Quickshell.env("HOSHIRA_TEST_SHOTS")
        property int frame: 0
        Image {
            anchors.fill: parent
            source: "assets/dusk.png"
            fillMode: Image.PreserveAspectCrop
            opacity: 0.53
        }
        Rectangle {
            anchors.fill: parent
            color: "#60161b28"
        }
        Rectangle { x: 508; y: 52; width: 1; height: 596; color: "#36ffffff" }
        component Caption: Text {
            color: "#fff4e9"
            font.family: Tokens.uiFont
            font.pixelSize: 19
            font.weight: Font.Medium
            y: 592
        }
        Caption { x: 258-width/2; text: "Naomi    /    Город" }
        Caption { x: 758-width/2; text: "На краю окна" }
        NaomiFigure { id: a; height: 448; x: 258-width/2; y: 109; playing: false }
        NaomiFigure { id: b; height: 448; x: 758-width/2; y: 109; playing: false; seated: true }
        function stroke(item: NaomiFigure, f: int): void {
            if (f === 0) item.leave();
            if (f > 0 && f < 49) {
                const head = item.head;
                item.pointAt(head.x+item.radius*0.73*Math.sin(f*0.34), head.y-item.radius*0.4);
            } else if (f === 49) item.leave();
        }
        Timer {
            id: shot
            running: true
            interval: win.frame ? 24 : 500
            onTriggered: {
                const n = win.frame;
                if (!a.ready || !b.ready) { console.error("Missing rig",a.ready,b.ready); Qt.exit(1); return; }
                win.contentItem.grabToImage(result => {
                    if (!result.saveToFile(win.dir+"/"+n+".png")) { Qt.exit(1); return; }
                    if (n === (win.video ? 287 : 7)) { console.log("NAOMI_RENDER_PASS"); Qt.quit(); return; }
                    if (win.video) {
                        win.stroke(a,n-65);
                        win.stroke(b,n-145);
                        if (n === 220) a.greet();
                        if (n === 242) b.perk();
                        a.advance(1/24); b.advance(1/24);
                    } else {
                        if (n === 0) {
                            for (let f=0;f<16;f++) {
                                win.stroke(a,f); win.stroke(b,f);
                                a.advance(0.04); b.advance(0.04);
                            }
                            if (Math.min(a.affection,b.affection)<0.9) { Qt.exit(1); return; }
                        } else if (n === 1) {
                            a.leave(); b.leave();
                            for (let f=0;f<60;f++) { a.advance(0.04); b.advance(0.04); }
                            if (Math.max(a.affection,b.affection)>0.05) { Qt.exit(1); return; }
                            a.blink = 1; b.blink = 1;
                        } else if (n===2) {
                            a.advance(0.42); b.advance(0.42); a.sleepy = 1; b.sleepy = 1;
                        } else {
                            // Record the full arc, including the turns of the wrist.
                            if (n === 3) a.greet();
                            const dt = [0.32,0.83,0.89,0.40][n-3];
                            for (let i=0;i<10;i++) { a.advance(dt/10); b.advance(dt/10); }
                            const expected = [0.5,1,0.5,0][n-3];
                            if (Math.abs(a.greeting-expected)>0.001) {
                                console.error("Unexpected wave pose",n,a.greeting); Qt.exit(1); return;
                            }
                        }
                    }
                    win.frame++;
                    shot.restart();
                });
            }
        }
    }
}
