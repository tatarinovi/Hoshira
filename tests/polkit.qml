pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules"

ShellRoot {
    QtObject {
        id: flow
        property string message: "Изменить параметры сети"
        property string actionId: "org.example.network.test"
        property var identities: [{string: "demo"}, {string: "operator"}]
        property var selectedIdentity: identities[0]
        property bool isCompleted: false
        property bool isCancelled: false
        property bool isResponseRequired: true
        property string inputPrompt: "Пароль"
        property string supplementaryMessage: ""
        property bool supplementaryIsError: false
        property bool failed: false
        property int attempts: 0
        function submit(text) {
            if (text !== "dummy") throw new Error("unexpected test response");
            attempts++;
            isResponseRequired = false;
        }
        function cancelAuthenticationRequest() { isCancelled = true }
    }
    Window {
        id: window
        width: 470
        height: 420
        visible: true
        PolkitDialog {
            id: form
            width: parent.width
            request: flow
        }
        Timer {
            interval: 160
            running: true
            onTriggered: {
                try { checks.exercise() }
                catch (e) { console.error(e.stack) }
                Qt.quit()
            }
        }
        TestCase {
            id: checks
            when: false
            function exercise() {
                const input = findChild(form,"polkitResponse");
                verify(form.implicitHeight <= window.height);
                compare(input.echoMode, TextInput.Password);
                tryVerify(() => input.activeFocus);
                input.text = "erase-on-change";
                flow.selectedIdentity = flow.identities[1];
                compare(input.text, "");
                input.text = "dummy";
                keyClick(Qt.Key_Return);
                compare(flow.attempts, 1);
                compare(input.text, "");
                verify(!input.enabled);
                form.submit();
                compare(flow.attempts, 1);
                flow.failed = true;
                flow.isResponseRequired = true;
                tryVerify(() => input.activeFocus);
                verify(!!form.hint);
                input.text = "erase-on-cancel";
                keyClick(Qt.Key_Escape);
                verify(flow.isCancelled);
                compare(input.text, "");
                verify(!input.enabled);
                flow.isCancelled = false;
                input.text = "erase-on-lock";
                form.request = null;
                compare(input.text, "");
                verify(!input.enabled);
                console.log("POLKIT_DIALOG_PASS");
            }
        }
    }
}
