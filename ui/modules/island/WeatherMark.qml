pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

Canvas {
    required property int code
    property bool night: false
    property color ink: Tokens.text
    property color accent: Tokens.accent
    implicitWidth: 26
    implicitHeight: 26
    onCodeChanged: requestPaint()
    onNightChanged: requestPaint()
    onInkChanged: requestPaint()
    onAccentChanged: requestPaint()
    onPaint: {
        const c = getContext("2d");
        c.reset(); c.scale(width/32,height/32);
        c.lineCap="round"; c.lineJoin="round"; c.lineWidth=2;
        c.strokeStyle=accent;
        function line(x,y,u,v) {
            c.beginPath(); c.moveTo(x,y); c.lineTo(u,v); c.stroke();
        }
        if (code < 3) {
            c.save();
            if (code > 0) { c.translate(12,-1); c.scale(.64,.64); }
            c.beginPath();
            if (night) {
                c.moveTo(15,4); c.bezierCurveTo(-5,11,10,39,27,21);
                c.bezierCurveTo(16,23,11,13,15,4); c.stroke();
            } else {
                c.arc(16,16,7,0,2*Math.PI); c.stroke();
                for (let i=0;i<8;i++) {
                    const x=Math.cos(i*Math.PI/4),y=Math.sin(i*Math.PI/4);
                    line(16+x*11,16+y*11,16+x*14,16+y*14);
                }
            }
            c.restore();
        }
        if (code===0) return;
        if (code===3) c.translate(0,4);
        c.strokeStyle=ink;
        c.beginPath(); c.moveTo(8,21); c.bezierCurveTo(0,21,0,11,7,11);
        c.bezierCurveTo(10,1,23,5,23,12); c.bezierCurveTo(31,11,31,21,24,21);
        c.closePath(); c.fillStyle=Tokens.panel; c.fill(); c.stroke();
        c.strokeStyle=accent;
        if (code>=95) {
            line(17,22,13,26); line(13,26,18,26); line(18,26,14,30);
        } else if (code===45 || code===48) {
            line(5,25,22,25); line(11,29,27,29);
        } else if (code>=51) {
            const snow=(code>=71 && code<=77) || code===85 || code===86;
            for (let i=0;i<3;++i) {
                const x=10+i*6, y=25+i%2*2;
                if (snow) { line(x-1.5,y,x+1.5,y); line(x,y-1.5,x,y+1.5); }
                else line(x,y,x-1.5,y+3);
            }
        }
    }
}
