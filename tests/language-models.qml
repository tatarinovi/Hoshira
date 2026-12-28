import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"

ShellRoot {
    CoreLink { id: core; executable: Quickshell.env("HOME") + "/backend" }
    Window {
        width: 540
        height: 760
        visible: true
        Loader {
            id: panel
            width: parent.width
            sourceComponent: LanguageModels { link: core }
        }
        Timer { interval: 140; running: true; onTriggered: test.runChecks() }
        TestCase {
            id: test
            when: false
            readonly property var service: core.languageModels
            function button(name) {
                const item = findChild(panel.item,name);
                verify(!!item,name);
                return item;
            }
            function ready() {
                tryVerify(() => !service.busy && service.models.length === 4);
                wait(30);
            }
            function runChecks() {
                ready();
                compare(service.runtimeBytes,1048576);
                const external = button("modelAction-eng");
                verify(!external.enabled && !external.visible);
                service.change("eng",true);
                service.change("eng",false);
                service.change("other",false);
                verify(!service.busy);
                mouseClick(button("modelAction-en_ru"));
                wait(35);
                verify(service.busy);
                panel.active = false;
                ready();
                verify(service.models[2].installed);
                compare(service.runtimeBytes,0);
                panel.active = true;
                ready();
                mouseClick(button("modelAction-en_ru"));
                wait(35);
                verify(!service.busy);
                mouseClick(button("modelAction-en_ru"));
                wait(35);
                verify(!button("confirmRemoval-en_ru").visible);
                mouseClick(button("modelAction-en_ru"));
                wait(35);
                mouseClick(button("confirmRemoval-en_ru"));
                ready();
                verify(!service.models[2].installed);
                mouseClick(button("modelAction-ru_en"));
                ready();
                compare(service.issue,"Модель недоступна");
                mouseClick(button("modelsRefresh"));
                ready();
                compare(service.issue,"");
                verify(!button("modelAction-ru_en").enabled);
                compare(service.runtimeError,"Нужен движок");
                console.log("MODELS_PAGE_PASS");
                Qt.quit();
            }
        }
    }
}
