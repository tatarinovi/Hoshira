import QtQuick
import Quickshell
import "services"

ShellRoot {
    KeepAwake {
        id: awake
        property int phase: 0
        Component.onCompleted: {
            hold(1);
            if (waiting || active) throw Error("invalid interval accepted");
            hold(30);
        }
        onWaitingChanged: if (!waiting) Qt.callLater(check)
        function check() {
            if (phase === 0) {
                if (!active || Math.abs(until-Date.now()-1800000)>4000) throw Error("start failed " + issue);
                phase++;
                hold(120);
            } else if (phase === 1) {
                if (!active || Math.abs(until-Date.now()-9000000)>4000) throw Error("extension");
                phase++;
                stop();
            } else if (phase === 3) {
                if (active || !issue) throw Error("denied");
                console.log("AWAKE_PASS");
                Qt.quit();
            }
        }
        onReleased: if (phase === 2) {
            if (active || busy || issue) throw Error("release");
            phase++;
            Qt.callLater(() => awake.hold(60));
        }
    }
}
