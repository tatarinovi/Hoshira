pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore
import Qt.labs.folderlistmodel
import Quickshell.Io
import "../design"

Popup {
    id: picker
    required property var extensions
    property bool directories: false
    property bool previewImages: true
    property string directoryTitle: Tr.t("common.folderGallery")
    property string imageTitle: Tr.t("pathPicker.selectWallpaper")
    property string directory: ""
    property string selection: ""
    property string problem: ""
    property bool hiddenFiles: false
    readonly property string home: pathOf(StandardPaths.writableLocation(StandardPaths.HomeLocation))
    readonly property string pictures: pathOf(StandardPaths.writableLocation(StandardPaths.PicturesLocation))
    signal chosen(url location, bool directoryOnly)

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(700, (parent?.width ?? 740) - 40)
    height: Math.min(548, (parent?.height ?? 588) - 40)
    padding: 20
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle { radius: Tokens.radius + 6; color: Qt.darker(Tokens.tint, 1.06) }
    Overlay.modal: Rectangle { color: Tokens.scrim }
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Tokens.fade }
        NumberAnimation { property: "scale"; from: 0.97; to: 1; duration: Tokens.revealMotion; easing.type: Easing.OutCubic }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Tokens.fade } }

    function fileUrl(path: string): url {
        return "file://" + path.split("/").map(s => encodeURIComponent(s)).join("/");
    }
    // FolderListModel decodes the path a second time before opening the
    // directory. Keep literal #, ? and percent escapes intact for that pass.
    function modelUrl(path: string): url {
        return fileUrl(path.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F"));
    }
    function pathOf(url: url): string {
        const value = url.toString();
        return value.startsWith("file:///") ? decodeURIComponent(value.slice(7)) : "";
    }
    function browse(folder: url, foldersOnly: bool): void {
        directories = foldersOnly;
        hiddenFiles = false;
        visit(pathOf(folder) || home);
        open();
    }
    function visit(path: string): void {
        const parts = [];
        for (const part of path.split("/")) {
            if (part === "..") parts.pop();
            else if (part && part !== ".") parts.push(part);
        }
        directory = "/" + parts.join("/");
        address.text = directory;
        address.cursorPosition = directory.length;
        selection = "";
        problem = "";
        entries.currentIndex = -1;
        entries.positionViewAtBeginning();
    }
    function typed(confirm = false): void {
        let path = address.text;
        if (path === "~" || path.startsWith("~/")) path = home + path.slice(1);
        if (!path.startsWith("/")) path = directory + "/" + path;
        inspect(path, confirm);
    }
    function inspect(path: string, confirm: bool): void {
        if (probe.running || !path) return;
        problem = "";
        probe.path = path;
        probe.confirm = confirm;
        probe.command = ["/usr/bin/test", "-d", path, "-a", "-r", path, "-a", "-x", path];
        probe.running = true;
    }
    function accept(path: string): void {
        if (!path || !visible) return;
        chosen(fileUrl(path), directories);
        close();
    }
    onClosed: {
        if (probe.running) probe.running = false;
        selection = "";
        problem = "";
    }
    onOpened: entries.forceActiveFocus()
    Shortcut {
        sequence: "Ctrl+L"
        enabled: picker.opened
        onActivated: { address.forceActiveFocus(); address.selectAll(); }
    }
    Process {
        id: probe
        property string path
        property bool confirm
        onExited: code => {
            if (!picker.visible) return;
            if (code === 0) {
                if (confirm) picker.accept(path);
                else picker.visit(path);
            } else if (!picker.directories && picker.extensions.some(glob => path.toLowerCase().endsWith(glob.slice(1)))) {
                picker.accept(path);
            } else picker.problem = picker.directories ? Tr.t("pathPicker.folderUnavailable") : Tr.t("pathPicker.specifyFolderPath");
        }
    }

    contentItem: ColumnLayout {
        spacing: 12
        RowLayout {
            PageText {
                objectName: "pathPickerTitle"
                heading: true
                Layout.fillWidth: true
                text: picker.directories ? picker.directoryTitle : picker.imageTitle
            }
            ActionButton {
                text: Tr.t("pathPicker.hidden")
                selected: picker.hiddenFiles
                onClicked: picker.hiddenFiles = !picker.hiddenFiles
            }
        }
        RowLayout {
            ActionButton {
                text: Tr.t("common.higher")
                leadingGlyph: "up"
                enabled: picker.directory !== "/"
                onClicked: picker.visit(picker.directory + "/..")
            }
            Field {
                id: address
                Layout.fillWidth: true
                Accessible.name: Tr.t("pathPicker.path")
                selectByMouse: true
                onAccepted: picker.typed()
                onTextEdited: {picker.selection = ""; picker.problem = "";}
                Keys.onDownPressed: entries.forceActiveFocus()
            }
            ActionButton { text: Tr.t("pathPicker.go"); enabled: !!address.text && !probe.running; onClicked: picker.typed() }
        }
        RowLayout {
            ActionButton { text: Tr.t("pathPicker.home"); leadingGlyph: "folder"; onClicked: picker.visit(picker.home) }
            ActionButton { visible: picker.previewImages; text: Tr.t("common.images"); leadingGlyph: "wallpaper"; onClicked: picker.inspect(picker.pictures,false) }
        }
        ListView {
            id: entries
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 3
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Backspace) picker.visit(picker.directory + "/..");
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    const active = currentItem as AbstractButton;
                    if (!active) return;
                    if (picker.selection && picker.selection === active.text) picker.accept(picker.selection);
                    else active.click();
                } else return;
                event.accepted = true;
            }
            model: listing.item
            Loader {
                id: listing
                active: picker.visible
                sourceComponent: FolderListModel {
                    folder: "file:///"
                    Component.onCompleted: folder = Qt.binding(() => picker.modelUrl(picker.directory))
                    showOnlyReadable: true
                    nameFilters: picker.extensions
                    showDirsFirst: true
                    showFiles: !picker.directories
                    showHidden: picker.hiddenFiles
                    caseSensitive: false
                    sortCaseSensitive: false
                }
            }
            delegate: AbstractButton {
                id: entry
                required property int index
                required property string fileName
                required property string filePath
                required property bool fileIsDir
                width: entries.width - 12
                height: 44
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                text: filePath
                Accessible.name: fileName
                readonly property bool highlighted: entries.currentIndex === index && entries.activeFocus
                background: Rectangle {
                    radius: Tokens.radius
                    color: picker.selection === entry.filePath || entry.highlighted ? Tokens.selected
                        : entry.hovered ? Tokens.hover : Tokens.surface
                }
                onClicked: {
                    if (fileIsDir) picker.visit(filePath);
                    else if (!picker.directories) {
                        entries.currentIndex = index;
                        picker.selection = filePath;
                        address.text = picker.directory;
                        picker.problem = "";
                    }
                    entries.forceActiveFocus();
                }
                onDoubleClicked: if (!fileIsDir && !picker.directories) picker.accept(filePath)
                contentItem: RowLayout {
                    spacing: 10
                    Item {
                        Layout.leftMargin: 8
                        Layout.preferredWidth: picker.previewImages ? 48 : 24
                        Layout.preferredHeight: 32
                        Glyph { anchors.centerIn: parent; visible: entry.fileIsDir; kind: "folder"; ink: Tokens.accent }
                        Image {
                            anchors.fill: parent
                            source: entry.fileIsDir || !picker.previewImages ? "" : picker.fileUrl(entry.filePath)
                            sourceSize: Qt.size(96,64)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                        }
                    }
                    PageText {
                        Layout.fillWidth: true
                        text: entry.fileName
                        color: entry.fileIsDir || !picker.directories ? Tokens.text : Tokens.muted
                        elide: Text.ElideMiddle
                    }
                    Glyph { visible: entry.fileIsDir; kind: "next"; Layout.rightMargin: 10; size: 16 }
                }
            }
            PageText {
                anchors.centerIn: parent
                visible: entries.count === 0
                text: picker.directories ? Tr.t("pathPicker.noSubfolders") : Tr.t("pathPicker.noFiles")
            }
        }
        RowLayout {
            PageText {
                Layout.fillWidth: true
                elide: Text.ElideMiddle
                text: picker.problem || (picker.directories ? picker.directory : picker.selection.split("/").pop() || picker.extensions.map(ext => ext.slice(2).toUpperCase()).join(" · "))
                color: picker.problem ? Tokens.warning : Tokens.muted
            }
            ActionButton { text: Tr.t("common.cancel"); onClicked: picker.close() }
            ActionButton {
                selected: true
                text: picker.directories ? Tr.t("pathPicker.chooseFolder") : picker.previewImages ? Tr.t("common.install") : Tr.t("pathPicker.importData")
                enabled: !probe.running && (picker.directories || !!picker.selection || address.text !== picker.directory)
                onClicked: {
                    if (address.text !== picker.directory) picker.typed(picker.directories);
                    else if (picker.directories) picker.inspect(picker.directory, true);
                    else picker.accept(picker.selection);
                }
            }
        }
    }
}
