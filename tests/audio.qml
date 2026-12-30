import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"
import "settings/Navigation.js" as Nav

ShellRoot {
    Window {
        visible: true
        width: 760
        height: 940
        AudioSettings {
            id: view
            width: parent.width
            link: CoreLink {}
        }
        Timer {
            interval: 200
            running: true
            onTriggered: {
                try { test.check(); } catch (e) { console.error(e, e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function check() {
                compare(Nav.find("HDMI",false)[0][0],Nav.audio);
                tryVerify(() => view.loaded && !view.busy);
                compare(view.devices.length, 2);
                const mic = findChild(view, "alsa_input.cam");
                const out = findChild(view, "alsa_output.hdmi");
                mic.edited(false);
                out.edited(false);
                compare(view.changes, 2);
                verify(view.hasChanges);
                out.edited(true);
                compare(view.changes, 1);
                findChild(view, "applyAudio").click();
                tryVerify(() => !view.busy && !view.changes);
                verify(!view.hasChanges);
                compare(findChild(view, "alsa_input.cam").current, false);
                compare(findChild(view, "alsa_output.hdmi").current, true);
                console.log("AUDIO_PAGE_PASS");
            }
        }
    }
}
