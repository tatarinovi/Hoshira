pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../design"

ColumnLayout {
    id: picker
    required property var windows
    property int sourceMode: 0
    property string issue: ""
    signal chosen(string appId, string caption)
    Layout.fillWidth: true
    readonly property var matches: {
        const word = search.text.toLowerCase().trim();
        if (sourceMode === 1)
            return windows.filter(w => w.app_id || w.title).map(w => ({app:w.app_id ?? "",title:w.title ?? "",name:w.title || w.app_id}))
                .filter(w => (w.name + " " + w.app).toLowerCase().includes(word));
        return DesktopEntries.applications.values.filter(a => a.name && !a.noDisplay
            && (a.name+" "+a.id).toLowerCase().includes(word)).sort((a,b) => a.name.localeCompare(b.name))
            .map(a => ({app:a.id,name:a.name,icon:a.icon,title:""}));
    }
    Process {
        id: pick
        command: ["niri","msg","-j","pick-window"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const win = JSON.parse(text);
                    if (win?.app_id || win?.title) {
                        picker.chosen(win.app_id ?? "",win.title ?? "");
                        return;
                    }
                } catch (_) {}
                picker.issue = Tr.t("rulePicker.windowSelectedSelectWindows");
            }
        }
        onExited: (code,status) => { if (code !== 0) picker.issue = Tr.t("rulePicker.failedChooseWindowNiri"); }
    }
    RowLayout {
        Layout.fillWidth: true
        ActionButton { text: Tr.t("common.programs"); Layout.fillWidth: true; selected: !picker.sourceMode; onClicked: picker.sourceMode = 0 }
        ActionButton { text: Tr.t("rulePicker.openItems"); Layout.fillWidth: true; selected: picker.sourceMode === 1; onClicked: picker.sourceMode = 1 }
        ActionButton {
            text: Tr.t("common.chooseWindow")
            leadingGlyph: "shot_select"
            enabled: !pick.running
            onClicked: { picker.issue = ""; pick.running = true; }
        }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        visible: !!text
        text: pick.running ? Tr.t("rulePicker.windowEscSelection") : picker.issue
        color: pick.running ? Tokens.accent : Tokens.warning
    }
    Field {
        id: search
        Layout.fillWidth: true
        placeholderText: picker.sourceMode ? Tr.t("rulePicker.titleIdWindows") : Tr.t("common.nameIdApps")
    }
    PageText { visible: !picker.matches.length; text: Tr.t("common.matchesNo") }
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight,206)
        model: picker.matches
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        delegate: ActionButton {
            id: item
            required property var modelData
            width: ListView.view.width
            height: 48
            text: modelData.name
            onClicked: picker.chosen(modelData.app,modelData.title)
            background: HoverFill { radius: Tokens.radius; targetColor: item.hovered ? Tokens.hover : "transparent" }
            contentItem: RowLayout {
                spacing: 10
                Image {
                    source: item.modelData.icon ? Quickshell.iconPath(item.modelData.icon,true) : ""
                    visible: status === Image.Ready
                    sourceSize: Qt.size(26,26)
                }
                ColumnLayout {
                    spacing: 1
                    PageText { Layout.fillWidth: true; text: item.text; color: Tokens.text }
                    PageText { Layout.fillWidth: true; text: item.modelData.app; font.pixelSize: Tokens.caption }
                }
            }
        }
    }
}
