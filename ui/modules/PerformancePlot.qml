pragma ComponentBehavior: Bound
import QtQuick
import "../design"

// Only the latest minute. Gaps in either sensor stay gaps in that line.
Canvas {
    id: graph
    required property var samples
    required property string field
    required property color ink
    property string thermalField: ""
    readonly property color thermalInk: Tokens.secondaryAccent
    onSamplesChanged: requestPaint()
    onInkChanged: requestPaint()
    onThermalInkChanged: requestPaint()
    onThermalFieldChanged: requestPaint()
    onFieldChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (width < 10 || height < 10 || !samples.length) return;
        const end = samples[samples.length-1].time_ms;
        // Leave headroom for temperatures above 100 Celsius.
        const top = thermalField ? Math.max(100, ...samples.map(p => Math.ceil((p[thermalField] ?? 0)/10)*10)) : 100;
        ctx.fillStyle = Qt.alpha(Tokens.text,0.10);
        ctx.fillRect(4, Math.round(height/2), width-8, 1);
        function line(key, color, maximum, fill) {
            const fade = ctx.createLinearGradient(0,0,0,height);
            fade.addColorStop(0,Qt.alpha(color,0.35));
            fade.addColorStop(1,Qt.alpha(color,0.02));
            ctx.strokeStyle = color;
            ctx.lineWidth = 2;
            ctx.lineJoin = "round";
            ctx.lineCap = "round";
            let prev = null;
            for (const point of samples) {
                const raw = point[key];
                if (raw == null) { prev = null; continue; }
                const value = typeof raw === "number" ? raw : raw.used * 100 / raw.total;
                const x = width-4-(end-point.time_ms)/60000*(width-8);
                const y = height-4-Math.max(0,value)/maximum*(height-8);
                if (prev && point.time_ms-prev.time < 3500) {
                    ctx.beginPath();
                    ctx.moveTo(prev.x,prev.y);
                    ctx.lineTo(x,y);
                    ctx.stroke();
                    if (fill) {
                        ctx.lineTo(x,height);
                        ctx.lineTo(prev.x,height);
                        ctx.fillStyle = fade;
                        ctx.fill();
                    }
                }
                prev = {x,y,time:point.time_ms};
            }
            if (prev) {
                ctx.fillStyle = color;
                ctx.beginPath();
                ctx.arc(prev.x,prev.y,3,0,2*Math.PI);
                ctx.fill();
            }
        }
        line(field,ink,100,true);
        if (thermalField) line(thermalField,thermalInk,top,false);
    }
}
