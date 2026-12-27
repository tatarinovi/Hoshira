pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"

ColumnLayout {
    id: profiles
    required property string executable
    required property var plan
    required property var outputs
    required property bool valid
    signal loaded(var draft)
    property var saved: ({})
    property string issue: ""
    property string removing: ""
    spacing: 10

    function execute(args: var): void {
        if (operation.running)
            return;
        issue = "";
        removing = "";
        operation.command = [executable, "displays", "profiles", ...args];
        operation.running = true;
    }
    function compatible(item: var): bool {
        const keys = Object.keys(item.models);
        return keys.length === Object.keys(outputs).length && keys.every(n => outputs[n]?.model === item.models[n]);
    }
    onVisibleChanged: if (visible) execute([])
    Component.onCompleted: if (visible) execute([])
    Process {
        id: operation
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const reply = JSON.parse(text);
                    if (reply.ok) {
                        profiles.saved = reply.profiles;
                        if (operation.command[3] === "save")
                            name.clear();
                    } else
                        profiles.issue = reply.error.message;
                } catch (e) {
                    profiles.issue = "Не удалось получить профили.";
                }
            }
        }
    }
    PageText {
        Layout.fillWidth: true
        text: "Сохраните текущую схему или выберите профиль. Экран изменится только после нажатия «Попробовать»."
        wrapMode: Text.Wrap
    }
    RowLayout {
        Field {
            id: name
            Layout.fillWidth: true
            placeholderText: "Название профиля"
            maximumLength: 48
            onAccepted: if (save.enabled) save.click()
        }
        ActionButton {
            id: save
            text: "Сохранить профиль"
            enabled: profiles.valid && !!name.text.trim() && !operation.running
            onClicked: profiles.execute(["save", name.text.trim(), JSON.stringify(profiles.plan)])
        }
    }
    PageText { visible: !!profiles.issue; text: profiles.issue; color: Tokens.warning; Layout.fillWidth: true; wrapMode: Text.Wrap }
    Repeater {
        model: Object.keys(profiles.saved)
        RowLayout {
            id: row
            required property string modelData
            readonly property var item: profiles.saved[modelData]
            readonly property bool supported: !!item && profiles.compatible(item)
            readonly property bool confirm: profiles.removing === modelData
            enabled: !operation.running
            ActionButton {
                text: row.modelData
                enabled: row.supported && !row.confirm
                Layout.fillWidth: true
                Layout.minimumWidth: 60
                onClicked: profiles.loaded(row.item.plan)
            }
            PageText {
                visible: !row.confirm
                text: row.supported ? Object.keys(row.item.plan).join("  ·  ") : "Другой набор экранов"
                Layout.maximumWidth: 180
            }
            ActionButton {
                visible: row.confirm
                text: "Отмена"
                onClicked: profiles.removing = ""
            }
            ActionButton {
                text: row.confirm ? "Удалить профиль" : "Удалить"
                onClicked: {
                    if (row.confirm)
                        profiles.execute(["delete",row.modelData]);
                    else
                        profiles.removing = row.modelData;
                }
            }
        }
    }
}
