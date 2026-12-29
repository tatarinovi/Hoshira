import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "services"
import "settings"
import "design"

ShellRoot {
    CoreLink { id: core }
    Binding { target: Tokens; property: "fonts"; value: core.fonts }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    FileView {
        id: config
        path: Quickshell.env("XDG_CONFIG_HOME") + "/starship.toml"
        preload: true
    }
    Window {
        visible: true
        width: 660
        height: 1200
        Loader {
            id: loader
            width: parent.width
            active: core.ready
            sourceComponent: Integrations { link: core }
        }
        Timer {
            interval: 100
            running: true
            onTriggered: {
                try { test.exercise(); }
                catch (e) { console.error(e.message, e.stack); Qt.exit(1); }
            }
        }
        TestCase {
            id: test
            when: false
            function exercise() {
                tryVerify(() => loader.item && loader.item.info.installed?.starship && !loader.item.sync.busy);
                const page = loader.item;
                const original = config.text();
                verify(original.includes("custom"));
                for (const key of ["fish", "bat", "zed", "strata"]) {
                    const row = findChild(page, "sync-" + key);
                    verify(row && !row.checkedState);
                }
                const toggle = findChild(page, "sync-starship");
                verify(toggle.enabled && !toggle.checkedState);
                verify(!findChild(page, "preview-starship"));
                config.reload();
                compare(config.text(), original);
                toggle.click();
                tryVerify(() => toggle.checkedState);
                tryVerify(() => { config.reload(); return config.text().includes("[palettes.hoshira]"); });
                verify(config.text().includes("custom"));
                tryVerify(() => toggle.enabled);
                toggle.click();
                tryVerify(() => !toggle.checkedState);
                tryVerify(() => { config.reload(); return config.text() === original; });
                console.log("INTEGRATIONS_PAGE_PASS");
                Qt.quit();
            }
        }
    }
}
