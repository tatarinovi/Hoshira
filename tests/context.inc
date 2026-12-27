    TestCase {
        id: inputTest
        when:false
        function clickAt(x,y){mouseClick(desktop.contentItem,x,y,Qt.RightButton);}
    }
    IpcHandler {
        target:"context-"+desktop.outputName
        function blank():void {inputTest.clickAt(12,12);}
        function card():void {inputTest.clickAt(desktop.width/2,112+(board.height-158)*0.16);}
    }
