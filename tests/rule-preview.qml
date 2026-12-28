import QtQuick
import QtTest
import Quickshell
import "settings"
ShellRoot {
    Window {
        visible: true
        width: 610
        height: 680
        color: "#222526"
        RulePreview {
            id: board
            x: 25; y: 30
            width: parent.width - 50
            appName: "Telegram"
            appIcon: ""
            wallpaper: ""
            screens: [{name:"DP-4",width:1920,height:1080},{name:"DP-3",width:2560,height:1440}]
            spaces: [{name:"Связь",output:"DP-3"},{name:"Код",output:"DP-4"}]
            values: ({width:1050,height:620,x:160,y:120,anchor:"bottom-right",output:"DP-4",workspace:"",radius:16,opacity:0.92,floating:true})
            onEdited: patch => values = Object.assign({},values,patch)
        }
        Timer {
            interval: 450; running: true
            onTriggered: {
                try { test.check(); } catch (e) { console.error(e, e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function button(root, label) {
                if (!root.visible) return null;
                if (root.text === label && root.click) return root;
                for (const child of root.children) {
                    const found = button(child,label);
                    if (found) return found;
                }
                return null;
            }
            function drag(handle, dx, dy) {
                const origin = findChild(board,handle);
                verify(!!origin);
                const start = origin.mapToItem(board, origin.width/2,origin.height/2);
                mousePress(board,start.x,start.y);
                mouseMove(board,start.x+dx,start.y+dy,30);
                mouseRelease(board,start.x+dx,start.y+dy);
                wait(40);
            }
            function check() {
                compare(board.wide,1920);
                compare(board.posX,710);
                compare(board.posY,340);
                drag("ruleMove",-35,-35);
                compare(board.values.x,280);
                compare(board.values.y,240);
                drag("ruleCorner3",35,35);
                compare(board.values.width,1170);
                compare(board.values.height,740);
                compare(board.values.x,160);
                compare(board.values.y,120);
                button(board,"Сбросить позицию").click();
                verify(board.values.x === null && board.values.y === null);
                button(board,"Связь").click();
                compare(board.wide,2560);
                compare(board.values.output,"");
                button(board,"DP-4").click();
                compare(board.wide,1920);
                compare(board.values.workspace,"");
                board.edited({floating:null,fullscreen:true});
                wait(70);
                button(board,"Сделать плавающим").click();
                verify(board.floating && !board.values.fullscreen);
                for (const corner of ["top-left", "top-right", "bottom-left", "bottom-right"]) {
                    board.edited({anchor:corner,x:120,y:150});
                    wait(40);
                    drag("ruleMove",35,35);
                    compare(board.values.x,corner.endsWith("left") ? 240 : 0);
                    compare(board.values.y,corner.startsWith("top") ? 270 : 30);
                }
                console.log("RULE_PREVIEW_PASS");
            }
        }
    }
}
