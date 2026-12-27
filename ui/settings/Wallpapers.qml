pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import "../design"
import "../modules"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    enabled: link.ready
    spacing: 12
    readonly property string sourcePath: gallerySource.current
    WallpaperGallery {
        id: gallerySource
        link: page.link
        output: outputs.output
        onConfiguredChanged: {
            page.chosenRoot = "";
            page.directory = Qt.binding(() => page.galleryRoot);
            grid.positionViewAtBeginning();
        }
    }
    readonly property int minutes: link.preferences.rotation_minutes ?? 0
    readonly property string rotationFolder: link.preferences.rotation_folder ?? ""
    readonly property var extensions: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
    property bool overview: false
    property string problem: ""
    property string chosenRoot: ""
    readonly property string galleryRoot: chosenRoot || gallerySource.folder.replace(/\/+$/, "") || "/"
    property string directory: galleryRoot
    readonly property url gallery: fileUrl(directory)
    readonly property bool nested: directory !== galleryRoot

    function visit(path: string, newRoot: bool): void {
        problem = "";
        // Keep navigation independent of wallpaper and rotation updates.
        chosenRoot = newRoot ? path : galleryRoot;
        directory = path;
        grid.currentIndex = -1;
        grid.positionViewAtBeginning();
    }
    function up(): void {
        if (nested)
            visit(directory.slice(0, directory.lastIndexOf("/")) || "/", false);
    }

    function fileUrl(path: string): url {
        return picker.fileUrl(path);
    }
    function pathOf(url: url): string {
        return picker.pathOf(url);
    }
    function save(path: string): void {
        problem = "";
        gallerySource.save(path);
    }
    function chooseFolder(path: string): void {
        if (path === gallerySource.configured)
            visit(path, true);
        else
            link.setOption("gallery_folder", path);
    }
    function select(file: url): void {
        problem = "";
        if (!pathOf(file)) {
            problem = "Выберите локальный файл.";
            return;
        }
        check.source = "";
        check.source = file;
    }
    function changePeriod(period: int): void {
        if (period && !rotationFolder) {
            problem = "Сначала укажите папку для автосмены.";
            return;
        }
        problem = "";
        link.setOption("rotation_minutes", period);
    }
    Image {
        id: check
        visible: false
        asynchronous: true
        sourceSize: Qt.size(32, 32)
        onStatusChanged: {
            if (status === Image.Ready) {
                const path = page.pathOf(source);
                const folder = path.slice(0, path.lastIndexOf("/")) || "/";
                if (folder !== page.directory)
                    page.visit(folder, true);
                page.save(path);
            } else if (status === Image.Error) {
                page.problem = "Не удалось открыть изображение. Выберите другой файл.";
            }
        }
    }
    PathPicker {
        id: picker
        extensions: page.extensions
        onChosen: (location, directoryOnly) => {
            page.problem = "";
            if (directoryOnly) page.chooseFolder(page.pathOf(location));
            else page.select(location);
        }
    }
    SettingsGroup {
        heading: "Фон рабочего стола"
        icon: "wallpaper"
        OutputPicker {
            id: outputs
            overrides: page.link.wallpapers
            onResetOutput: page.save("")
            onOutputChanged: check.source = ""
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 18
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredWidth: 340
                Layout.preferredHeight: width * 9 / 16
                radius: Tokens.radius
                color: Tokens.surface
                clip: true
                Wallpaper {
                    id: preview
                    anchors.fill: parent
                    path: page.sourcePath
                    radius: page.overview ? Math.round(blur.value) : 0
                }
                DropArea {
                    anchors.fill: parent
                    onDropped: drop => {
                        if (drop.hasUrls)
                            page.select(drop.urls[0]);
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 280
                spacing: Tokens.gap
                PageText {
                    Layout.fillWidth: true
                    heading: true
                    text: page.sourcePath.split("/").pop() || "Сумерки · Sorae"
                }
                PageText {
                    Layout.fillWidth: true
                    visible: preview.failedSource === preview.requested
                    text: "Файл недоступен. Показаны встроенные обои."
                    color: Tokens.warning
                    wrapMode: Text.WordWrap
                }
                RowLayout {
                    ActionButton {
                        text: "Выбрать файл"
                        selected: true
                        onClicked: picker.browse(page.gallery, false)
                    }
                    ResetButton {
                        field: "Обои"
                        enabled: !!page.link.wallpapers[outputs.output]
                        hint: outputs.output === "*" ? "Встроенные обои" : "Использовать общие"
                        onClicked: page.save("")
                    }
                }
            }
        }
        RowLayout {
            PageText { text: "Размытие в Overview"; Layout.fillWidth: true }
            LevelSlider {
                id: blur
                Layout.fillWidth: true
                value: page.link.overviewBlur
                to: 64
                stepSize: 1
                Accessible.name: "Размытие в Overview"
                onPressedChanged: {
                    if (pressed)
                        page.overview = true;
                    else if (Math.round(value) !== page.link.overviewBlur)
                        page.link.send({v: 1, op: "set", key: "overview_blur", value: Math.round(value)});
                }
            }
            PageText { font.family: Tokens.numberFont; text: Math.round(blur.value); Layout.preferredWidth: 22 }
            ActionButton {
                text: "Предпросмотр"
                selected: page.overview
                onClicked: page.overview = !page.overview
            }
            ResetButton {
                field: "Размытие в Overview"
                hint: "По умолчанию · 40"
                enabled: page.link.overviewBlur !== 40
                onClicked: page.link.send({v: 1, op: "set", key: "overview_blur", value: 40})
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: page.problem !== ""
            text: page.problem
            color: Tokens.warning
            wrapMode: Text.WordWrap
        }
    }
    SettingsGroup {
        heading: "Галерея"
        icon: "wallpaper"
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                id: upButton
                leadingGlyph: "up"
                text: "Вверх"
                visible: page.nested
                onClicked: page.up()
            }
            ActionButton {
                id: rootButton
                Layout.maximumWidth: 170
                leadingGlyph: "folder"
                text: page.galleryRoot.split("/").pop() || "/"
                selected: !page.nested
                onClicked: page.visit(page.galleryRoot, false)
                Hint { showing: rootButton.hovered; text: page.galleryRoot }
            }
            PageText {
                Layout.fillWidth: true
                elide: Text.ElideMiddle
                text: page.nested ? "›  " + page.directory.slice(page.galleryRoot.length).split("/").filter(Boolean).join("  ›  ") : ""
            }
            ActionButton {
                text: "Открыть папку"
                onClicked: picker.browse(page.gallery, true)
            }
            ResetButton {
                field: "Папка галереи"
                hint: "Вернуть папку по умолчанию"
                enabled: !!gallerySource.configured
                onClicked: page.link.setOption("gallery_folder", "")
            }
        }
        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.preferredHeight: count ? Math.min(2, Math.ceil(count / columns)) * cellHeight : 52
            clip: true
            readonly property int columns: Math.max(2, Math.floor(width / 145))
            cellWidth: Math.max(1, Math.floor((width - 10) / columns))
            cellHeight: Math.floor(cellWidth * 9 / 16) + 32 + Tokens.delta
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Backspace && page.nested) {
                    page.up();
                    event.accepted = true;
                }
            }
            model: FolderListModel {
                id: entries
                folder: "file:///"
                Component.onCompleted: folder = Qt.binding(() => picker.modelUrl(page.directory))
                nameFilters: page.extensions
                caseSensitive: false
                sortCaseSensitive: false
                showDirsFirst: true
                showOnlyReadable: true
            }
            delegate: AbstractButton {
                id: tile
                required property string filePath
                required property string fileName
                required property bool fileIsDir
                Accessible.name: (fileIsDir ? "Папка " : "") + fileName
                width: grid.cellWidth - Tokens.gap
                height: grid.cellHeight - Tokens.gap
                hoverEnabled: true
                onClicked: {
                    if (fileIsDir)
                        page.visit(filePath, false);
                    else
                        page.select(page.fileUrl(filePath));
                }
                Hint { showing: tile.hovered && caption.truncated; text: tile.fileName }
                background: ColumnLayout {
                    spacing: 4
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Tokens.radius
                        color: tile.hovered ? Tokens.hover : Tokens.surface
                        Glyph {
                            visible: tile.fileIsDir
                            anchors.centerIn: parent
                            kind: "folder"
                            ink: Tokens.accent
                            size: 36
                            stroke: 1.5
                        }
                        Image {
                            anchors.fill: parent
                            source: tile.fileIsDir ? "" : page.fileUrl(tile.filePath)
                            sourceSize: Qt.size(320, 180)
                            fillMode: Image.PreserveAspectCrop
                            clip: true
                            asynchronous: true
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: tile.fileIsDir ? Tokens.radius : 0
                            color: "transparent"
                            border.color: Tokens.accent
                            border.width: tile.filePath === page.sourcePath || tile.hovered || tile.visualFocus ? 2 : 0
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PageText {
                            id: caption
                            Layout.fillWidth: true
                            text: tile.fileName
                            color: tile.fileIsDir ? Tokens.text : Tokens.muted
                            font.pixelSize: Tokens.caption
                        }
                        Glyph { visible: tile.fileIsDir; kind: "next"; size: 15; ink: Tokens.accent }
                    }
                }
            }
            PageText {
                anchors.centerIn: parent
                visible: !grid.count
                text: entries.status === FolderListModel.Loading ? "Загрузка…" : "Нет доступных папок и изображений"
            }
        }
    }
    SettingsGroup {
        heading: "Автосмена"
        icon: "history"
        RowLayout {
            Item { Layout.fillWidth: true }
            ActionButton {
                text: page.rotationFolder === page.directory ? "Папка выбрана" : "Использовать эту папку"
                // Folders sort first. A directory without direct images cannot rotate.
                enabled: entries.status === FolderListModel.Ready && entries.count > 0
                    && !entries.get(entries.count - 1, "fileIsDir") && page.rotationFolder !== page.directory
                onClicked: {
                    page.problem = "";
                    page.link.setOption("rotation_folder", page.directory);
                }
            }
            ResetButton {
                field: "Папка автосмены"
                hint: "Забыть выбор папки и отключить автосмену"
                enabled: !!page.rotationFolder
                onClicked: page.link.send({v: 1, op: "set", key: "preferences", value: {rotation_folder: "", rotation_minutes: 0}})
            }
        }
        PageText {
            Layout.fillWidth: true
            elide: Text.ElideMiddle
            text: "Для экранов с общими обоями" + (page.rotationFolder ? "  ·  " + page.rotationFolder : "")
        }
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.gap
            Repeater {
                model: [0, 5, 15, 30, 60, 1440]
                ActionButton {
                    required property int modelData
                    text: modelData === 0 ? "Выкл." : modelData === 1440 ? "Раз в сутки" : modelData === 60 ? "Раз в час" : modelData + " мин"
                    enabled: !modelData || !!page.rotationFolder
                    selected: page.minutes === modelData
                    onClicked: page.changePeriod(modelData)
                }
            }
            Field {
                id: period
                width: 112
                enabled: !!page.rotationFolder
                Accessible.name: "Период автосмены от 5 до 1440 минут"
                placeholderText: "5–1440 мин"
                rightPadding: text ? 46 : 10
                PageText {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    visible: parent.text !== ""
                    text: "мин ↵"
                }
                text: page.minutes > 0 ? String(page.minutes) : ""
                validator: IntValidator { bottom: 5; top: 1440 }
                maximumLength: 4
                color: !text || acceptableInput ? Tokens.text : Tokens.warning
                onAccepted: {
                    if (acceptableInput)
                        page.changePeriod(Number(text));
                    focus = false;
                }
                onActiveFocusChanged: if (!activeFocus)
                    text = Qt.binding(() => page.minutes > 0 ? String(page.minutes) : "")
            }
            ResetButton {
                field: "Период автосмены"
                hint: "Отключить автосмену"
                enabled: page.minutes !== 0 || !!period.text
                onClicked: page.changePeriod(0)
            }
        }
    }
}
