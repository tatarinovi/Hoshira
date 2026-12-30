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
        property bool closedEditor: false
        RegionPicker {
            id: picker
            anchors.fill: parent
            video: false
            executable: Quickshell.env("HOME") + "/bin/local-test"
            output: "test"
            framePath: Quickshell.env("HOME") + "/frame.png"
            resultPath: Quickshell.env("HOME") + "/result.png"
            onCommit: console.error("Unexpected PNG commit")
            onDismiss: win.closedEditor = true
        }
        Timer { interval: 160; running: true; onTriggered: test.runTest() }
        TestCase {
            id: test
            when: false
            function runTest() {
                try {
                    picker.selection = Qt.rect(100,80,600,300);
                    const editor = findChild(picker,"shotEditor");
                    tryCompare(editor.frame,"status",Image.Ready);
                    waitForRendering(editor)
                    wait(100);
                    editor.forceActiveFocus();
                    if (Quickshell.env("OCR_TEST")==="direct") {
                        mouseClick(findChild(editor,"shotMore"));
                        wait(80);
                        mouseClick(findChild(editor,"shotTranslate"));
                    } else keyClick(Qt.Key_O);
                    tryVerify(() => !!findChild(editor,"shotOcr"));
                    const pane = findChild(editor,"shotOcr");
                    tryCompare(pane,"busy",false,7000);
                    const field = findChild(pane,"ocrResult");
                    const copy = findChild(pane,"ocrCopy");
                    const mode = Quickshell.env("OCR_TEST");
                    if (mode === "missing" || mode === "empty") {
                        verify(pane.issue.length > 0);
                        verify(!copy.enabled);
                        keyClick(Qt.Key_Escape);
                        tryVerify(() => !findChild(editor,"shotOcr"));
                        verify(!win.closedEditor);
                        compare(picker.selection.width,600);
                    } else {
                        compare(pane.issue,"");
                        verify(!pane.languages.some(m => m.code === "osd"));
                        verify(pane.languages.some(m => m.code === "eng"));
                        verify(field.text.includes("HELLO HOSHIRA"), field.text);
                        verify(!field.text.includes("OUTSIDE"));
                        if (mode === "dual") {
                            compare(pane.languages[0].code, "rus+eng");
                            verify(field.text.includes("ПРИВЕТ"), field.text);
                            mouseClick(findChild(pane,"ocr-eng"));
                            mouseClick(findChild(pane,"ocrRetry"));
                            tryCompare(pane,"busy",false,7000);
                            verify(!pane.issue);
                        }
                        if (mode === "translation" || mode === "direct") {
                            tryVerify(() => !!findChild(pane, "translate-en_ru"));
                            verify(!findChild(pane, "translate-ru_en"));
                            if (mode === "translation") {
                                field.select(0,5);
                                mouseClick(findChild(pane,"translate-en_ru"));
                            }
                            tryCompare(findChild(pane,"translatedText"),"text","Привет");
                            compare(field.text, "HELLO HOSHIRA");
                            mouseClick(findChild(pane, "copyTranslation"));
                            tryVerify(() => Quickshell.clipboardText === "Привет");
                            console.log("SHOT_OCR_PASS", mode);
                            Qt.quit();
                            return;
                        }
                        field.forceActiveFocus();
                        keyClick(Qt.Key_End);
                        keyClick(Qt.Key_Return);
                        keyClick(Qt.Key_K);
                        verify(field.text.includes("k"),field.text);
                        verify(!win.closedEditor);
                        field.select(0,5);
                        keyClick(Qt.Key_C, Qt.ControlModifier);
                        tryVerify(() => Quickshell.clipboardText === "HELLO");
                        verify(!win.closedEditor);
                        const expected = mode === "full" ? field.text : "HOSHIRA";
                        if (mode === "full") field.deselect();
                        else field.select(6, 6 + expected.length);
                        mouseClick(copy);
                        tryVerify(() => win.closedEditor);
                        tryVerify(() => Quickshell.clipboardText === expected);
                    }
                    console.log("SHOT_OCR_PASS", mode);
                } catch (e) {
                    console.error("OCR test failed",e.stack);
                }
                Qt.quit();
            }
        }
    }
}
