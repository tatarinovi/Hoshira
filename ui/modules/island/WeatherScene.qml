pragma ComponentBehavior: Bound
import QtQuick

// Paint at card size, only on weather or geometry changes.
Canvas {
    id: scene
    required property string phase
    required property int code
    required property real corner
    onCornerChanged: requestPaint()
    onPhaseChanged: requestPaint()
    onCodeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        if (width < 1 || height < 1) return;
        const c = getContext("2d");
        c.reset();
        c.save();
        if (corner > 0) {
            c.beginPath();
            c.roundedRect(0,0,width,height,corner,corner);
            c.clip();
        }
        c.scale(width/340,height/90);
        const night = phase === "night";
        const snow = (code >= 71 && code <= 77) || code === 85 || code === 86;
        const storm = code >= 95;
        const wet = code >= 51 && !snow;
        const fog = code === 45 || code === 48;
        const sky = {
            dawn:["#65588d","#fda594","#ffe5bb"],
            day:["#407eb6","#92cae0","#ffefd4"],
            dusk:["#594672","#f28570","#ffc679"],
            night:["#10152e","#35477c","#8075ab"]
        }[phase];
        const gradient = c.createLinearGradient(0,0,0,66);
        gradient.addColorStop(0,sky[0]);
        gradient.addColorStop(.68,sky[1]);
        gradient.addColorStop(1,sky[2]);
        c.fillStyle = gradient;
        c.fillRect(0,0,340,90);
        function dot(x,y,r,color) {
            // Keep the sun, moon and stars round as the forecast card changes height.
            c.save();
            c.translate(x,y);
            c.scale(1, width * 90 / (height * 340));
            c.fillStyle = color;
            c.beginPath(); c.arc(0,0,r,0,Math.PI*2); c.fill();
            c.restore();
        }
        if (night && code < 3) {
            for (let i=0;i<44;++i) dot(145+i*73%199,i*17%48,.38+(i%5)*.11,"#c9e0fc");
        }
        const sy = phase === "day" || night ? 23 : 47;
        const glow = c.createRadialGradient(269,sy,7,269,sy,58);
        glow.addColorStop(0,night ? "rgba(183,212,255,.38)" : "rgba(255,225,158,.8)");
        glow.addColorStop(1,"rgba(255,220,166,0)");
        c.fillStyle=glow; c.fillRect(205,0,135,90);
        dot(269,sy,night ? 8 : 11,night ? "#e2edff" : "#fff4c5");
        if (code > 0) {
            c.fillStyle = storm ? "rgba(26,26,57,.79)" : snow ? "rgba(197,217,234,.62)"
                : wet || fog || code === 3 ? "rgba(63,83,108,.65)" : "rgba(246,213,193,.09)";
            c.fillRect(0,0,340,90);
            for (let i=0;i<(code < 3 ? code*12 : 60);++i) {
                const x=135+i*47%230, y=(i*31%40)*.55+(i%3)*8;
                c.fillStyle= wet ? "rgba(33,43,67,.17)" : "rgba(255,248,239,.14)";
                c.beginPath(); c.ellipse(x-20,y,25+i%24,2+i%6); c.fill();
            }
        }
        for (let layer=0;layer<5;++layer) {
            const color = ["rgba(76,64,100,.32)","rgba(57,55,85,.48)","rgba(29,45,65,.64)","#1c2b40","#101e30"][layer];
            c.fillStyle=color; c.beginPath(); c.moveTo(0,90);
            for (let x=0;x<=340;x++) {
                const u=x+layer*73;
                const y=52+layer*7+6*Math.sin(u*.043)+3*Math.sin(u*.102)+1.4*Math.sin(u*.27)+Math.sin(u*1.3)
                    - Math.max(0,x-283)*.31;
                c.lineTo(x,y);
                if (layer >= 3 && x%4===0) {
                    const h=(3+(x*17%11))*(layer===4 ? 1 : .5)*(x>287 ? 1.55 : .6);
                    for (let j=0;j<3;j++) {
                        c.lineTo(x-h*(.22-j*.04),y-j*h*.24);
                        c.lineTo(x,y-h*(.6+j*.24));
                        c.lineTo(x+h*(.22-j*.04),y-j*h*.24);
                    }
                    c.lineTo(x,y);
                }
            }
            c.lineTo(340,90); c.fill();
            if (fog || snow) {
                c.fillStyle=fog ? "rgba(210,220,225,.25)" : "rgba(216,233,255,.10)";
                c.fillRect(0,0,340,90);
            }
        }
        if (storm) {
            c.strokeStyle="#fff3cb"; c.lineWidth=1.6;
            c.beginPath(); c.moveTo(288,10); c.lineTo(275,29); c.lineTo(282,27); c.lineTo(267,47); c.stroke();
        }
        if (wet || snow) {
            for (let i=0;i<82;i++) {
                const x=135+i*139%211,y=(i*53)%91;
                if (snow) dot(x,y,.6+i%3*.43,"rgba(255,255,255,.82)");
                else {
                    c.strokeStyle="rgba(217,232,254,.4)"; c.lineWidth=.75;
                    c.beginPath(); c.moveTo(x,y); c.lineTo(x-2,y+5+i%4); c.stroke();
                }
            }
        }
        const shade = c.createLinearGradient(0,0,305,0);
        shade.addColorStop(0,"rgba(16,22,34,.96)");
        shade.addColorStop(.70,"rgba(16,22,34,.72)");
        shade.addColorStop(1,"rgba(16,22,34,0)");
        c.fillStyle=shade; c.fillRect(0,0,340,90);
        c.restore();
    }
}
