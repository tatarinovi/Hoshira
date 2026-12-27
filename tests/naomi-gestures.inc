    Timer {
        id: gestureTimer
        interval: 750
        running: true
        onTriggered: {
            try { gesture.runAll(); } catch (e) { console.error(e.stack); Qt.exit(1); }
        }
    }
    TestCase {
        id: gesture
        when: false
        function runAll() {
            for (let i=0;i<2;i++) {
                tryVerify(()=>actor.seated === (i===1) && !actor.transitioning && actor.ready);
                const cx=actor.head.x, cy=actor.head.y;
                mouseMove(actor,cx,cy);
                wait(300);
                verify(actor.affection < .1, "hover must not pet");
                if (i===1) mousePress(actor,cx,cy);
                for (let j=0;j<18;j++)
                    mouseMove(actor,cx+actor.radius*0.72*Math.sin(j*0.65),cy,20,i===1 ? Qt.LeftButton : Qt.NoButton);
                if (i===1) mouseRelease(actor,cx,cy);
                verify(!surface.placed);
                tryVerify(()=>actor.affection>0.8);
                mouseMove(actor,actor.width*0.45,actor.height*0.4);
                tryVerify(()=>actor.affection<0.1);
                mouseClick(actor,actor.width*0.45,actor.height*0.4);
            }
            tryVerify(()=>!actor.seated && !actor.transitioning);
            mouseClick(actor,actor.head.x,actor.head.y);
            tryVerify(()=>actor.greeting>0.95);
            verify(!actor.seated && !surface.placed);
            tryVerify(()=>actor.greeting===0);
            mouseClick(actor,actor.width*0.45,actor.height*0.4,Qt.RightButton);
            tryVerify(()=>surface.menu);
            mouseClick(actor,actor.width*0.45,actor.height*0.4,Qt.RightButton);
            tryVerify(()=>!surface.menu);
            console.log("NAOMI_GESTURES_PASS");
        }
    }
