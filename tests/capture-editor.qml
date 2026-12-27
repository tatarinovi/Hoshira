pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules"

ShellRoot {
    Window {
        id: win
        visible: true
        width: 960
        height: 640
        RegionPicker {
            id: picker
            anchors.fill: parent
            video: false
            output: "test"
            framePath: Quickshell.env("HOME")+"/frame.png"
            resultPath: Quickshell.env("HOME")+"/marked.png"
            onCommit: {
                console.log("SHOT_EDITOR_PASS");
                Qt.quit();
            }
        }
        Timer { interval: 180; running: true; onTriggered: test.draw() }
        TestCase {
            id: test
            when: false
            function draw() {
                picker.selection=Qt.rect(100,80,600,300);
                const ed=findChild(picker,"shotEditor");
                verify(!!ed);
                tryCompare(ed.frame,"status",Image.Ready);
                ed.forceActiveFocus();
                keyClick(Qt.Key_A);
                mouseDrag(picker,130,110,100,50);
                keyClick(Qt.Key_R);
                mouseDrag(picker,315,120,100,60);
                keyClick(Qt.Key_B);
                mouseDrag(picker,130,280,280,60);
                keyClick(Qt.Key_P);
                mousePress(picker,470,140);
                mouseMove(picker,500,110);
                mouseMove(picker,530,155);
                mouseMove(picker,580,105);
                mouseRelease(picker,580,105);
                keyClick(Qt.Key_N);
                mouseClick(picker,610,140);
                mouseClick(picker,655,140);
                compare(ed.marks[4].value,1);
                compare(ed.marks[5].value,2);
                keyClick(Qt.Key_T);
                mouseClick(picker,515,260);
                const input=findChild(ed,"shotText");
                input.text="raw";
                keyClick(Qt.Key_Return);
                compare(ed.marks.length,7);
                keyClick(Qt.Key_V);
                compare(ed.tool,"select");
                mouseDrag(picker,180,135,20,20);
                compare(ed.selected,0);
                compare(ed.current.x,50);
                mouseDrag(picker,250,180,15,12);
                compare(ed.current.ex,165);
                compare(ed.current.ey,112);
                ed.style("#ff565e",5);
                compare(ed.current.weight,5);
                keyClick(Qt.Key_Z,Qt.ControlModifier);
                compare(ed.marks[0].weight,3);
                keyClick(Qt.Key_Y,Qt.ControlModifier);
                compare(ed.marks[0].weight,5);
                mouseClick(picker,365,150);
                mouseDrag(picker,415,180,22,10);
                compare(ed.current.ex,337);
                mouseDrag(picker,300,300,12,-10);
                compare(ed.current.y,190);
                mouseDrag(picker,500,110,0,20);
                compare(ed.current.points[3],50);
                mouseClick(picker,655,140);
                keyClick(Qt.Key_Down,Qt.ShiftModifier);
                compare(ed.current.y,70);
                keyClick(Qt.Key_Delete);
                compare(ed.marks.length,6);
                keyClick(Qt.Key_Z,Qt.ControlModifier);
                compare(ed.marks[5].value,2);
                mouseDoubleClickSequence(picker,520,268);
                tryCompare(input,"visible",true);
                input.text="edited";
                keyClick(Qt.Key_Return);
                compare(ed.marks[6].text,"edited");
                mouseClick(picker,350,150);
                compare(ed.selected,1);
                keyClick(Qt.Key_S,Qt.ControlModifier);
            }
        }
    }
}
