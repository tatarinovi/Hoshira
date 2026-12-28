pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property UpdateService service: link.updates
    readonly property var shell: service.sources.sorae
    readonly property string wallpaper: link.wallpapers[Screen.name] ?? link.wallpapers["*"] ?? ""
    readonly property var periods: [0,6,12,24]
    readonly property var labels: ["Вручную", "Каждые 6 часов", "Каждые 12 часов", "Раз в сутки"]
    readonly property string shellState: ({
        current: "Установлена актуальная версия", available: "Доступно обновление",
        local_ahead: "Локальная версия новее", diverged: "История веток разошлась",
        different: "Версии различаются, проверьте историю", error: "Ошибка проверки"
    })[shell?.state] ?? "Нет данных"
    spacing: 14
    Component.onCompleted: service.inspect()
    Connections {
        target: page.service
        function onSourcesChanged(): void { review.close(); }
        function onAurChanged(): void { review.close(); }
        function onBusyChanged(): void { if (page.service.busy) review.close(); }
    }
    component Primary: ActionButton {
        id: action
        background: Rectangle {
            radius: Tokens.radius
            color: action.down ? Qt.darker(Tokens.accent,1.1) : action.hovered ? Qt.lighter(Tokens.accent,1.1) : Tokens.accent
            border.color: action.visualFocus ? Tokens.text : "transparent"
        }
        contentItem: PageText {
            heading: true
            color: Tokens.accentInk
            font.pixelSize: Tokens.body
            horizontalAlignment: Text.AlignHCenter
            text: action.text
        }
    }
    component Block: Rectangle {
        default property alias fields: layout.data
        Layout.fillWidth: true
        radius: Tokens.radius + 4
        color: Qt.alpha(Tokens.text,0.052)
        implicitHeight: layout.implicitHeight + 30
        ColumnLayout {
            id: layout
            anchors.fill: parent
            anchors.margins: 15
            spacing: 10
        }
    }
    PageText {
        visible: !!text
        text: page.service.issue || page.service.note
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: page.service.issue ? Tokens.warning : Tokens.text
    }
    Item {
        Popup {
            id: review
            objectName: "upgradeReview"
            parent: Overlay.overlay
            anchors.centerIn: parent
            modal: true
            focus: true
            implicitWidth: Math.min(540, parent.width - 32)
            padding: 18
            property string target: ""
            property bool allowAur: false
            onTargetChanged: allowAur = false
            readonly property bool isShell: target === "sorae"
            readonly property var rows: isShell ? [] : (page.service.sources.pacman?.items ?? [])
                .concat(target === "all" ? page.service.sources.aur?.items ?? [] : [])
            function ask(kind: string): void {
                allowAur = false;
                target = kind;
                open();
            }
            background: PopupSurface {}
            contentItem: ColumnLayout {
                spacing: 11
                PageText { heading: true; text: review.isShell ? "Обновление Sorae" : "Полное обновление системы" }
                PageText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: review.isShell
                        ? "Обновить чистую ветку main, пересобрать ядро и перезагрузить интерфейс. Сохраните работу перед запуском."
                        : "Пакетов в списке — " + review.rows.length + ". Состав может измениться. Стандартные вопросы будут подтверждены автоматически." + (review.target === "all" ? " Для установки AUR и зависимостей polkit может запросить права повторно." : "")
                }
                SettingToggle {
                    visible: !review.isShell && page.service.canUpgrade("all") && page.service.canUpgrade("system")
                    objectName: "includeAur"
                    text: "Включить пакеты AUR"
                    current: review.target === "all"
                    onEdited: state => review.target = state ? "all" : "system"
                }
                PageText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: Tokens.accent
                    text: review.isShell ? "main  ·  " + (page.shell?.current || "").slice(0,9) + " → " + (page.shell?.latest || "").slice(0,9)
                        : review.target === "all" ? "Репозитории и AUR · paru + polkit" : "Репозитории · pacman + polkit"
                }
                ListView {
                    id: reviewList
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(144,count * (32 + Tokens.delta))
                    visible: !!count
                    clip: true
                    model: review.rows
                    ScrollBar.vertical: ScrollBar {}
                    delegate: PackageRow {
                        required property var modelData
                        entry: modelData
                        width: reviewList.width - 9
                        height: 32 + Tokens.delta
                    }
                }
                SettingToggle {
                    objectName: "allowAurBuilds"
                    visible: review.target === "all"
                    text: "Разрешаю сборку и установку пакетов AUR без просмотра PKGBUILD"
                    current: review.allowAur
                    onEdited: state => review.allowAur = state
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    ActionButton { objectName: "cancelUpgrade"; text: "Отмена"; onClicked: review.close() }
                    Primary {
                        objectName: "confirmUpgrade"
                        text: "Обновить"
                        enabled: page.service.canUpgrade(review.target) && (review.target !== "all" || review.allowAur)
                        onClicked: {
                            review.close();
                            page.service.upgrade(review.target,review.allowAur);
                        }
                    }
                }
            }
        }
        id: banner
        Layout.fillWidth: true
        implicitHeight: intro.implicitHeight + 38
        readonly property int radius: Tokens.radius + 4
        clip: true
        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
        layer.effect: MultiEffect { maskEnabled: true; maskSource: mask }
        Rectangle {
            id: mask
            anchors.fill: parent
            visible: false
            radius: banner.radius
            layer.enabled: banner.layer.enabled
        }
        Image {
            id: image
            width: parent.width
            height: Math.max(parent.height, width * sourceSize.height / Math.max(1, sourceSize.width))
            y: (parent.height - height) * 0.79
            asynchronous: true
            sourceSize: Qt.size(1440,720)
            property string failed: ""
            source: page.wallpaper && failed !== page.wallpaper
                ? "file://" + page.wallpaper.split("/").map(encodeURIComponent).join("/")
                : Qt.resolvedUrl("../assets/dusk.png")
            onStatusChanged: if (status === Image.Error && page.wallpaper) failed = page.wallpaper
            fillMode: Image.PreserveAspectCrop
            verticalAlignment: Image.AlignVCenter
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Tokens.panel, 0.99) }
                GradientStop { position: 0.47; color: Qt.alpha(Tokens.panel, 0.84) }
                GradientStop { position: 1; color: Qt.alpha(Tokens.panel, 0.04) }
            }
        }
        Rectangle {
            visible: !banner.layer.enabled
            anchors.fill: parent
            anchors.margins: -banner.radius
            color: "transparent"
            radius: banner.radius * 2
            border.width: banner.radius
            border.color: Tokens.panel
        }
        ColumnLayout {
            id: intro
            anchors.fill: parent
            anchors.margins: 19
            spacing: 8
            PageText { heading: true; font.pixelSize: 26 + Tokens.delta; text: "Sorae Shell" }
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Tokens.text
                text: "main  ·  " + page.shellState + (page.shell?.stale && page.shell?.checked_at ? "  ·  Данные устарели" : "")
            }
            PageText {
                visible: !!text
                Layout.fillWidth: true
                text: page.shell?.error?.message ?? ""
                wrapMode: Text.Wrap
                color: Tokens.warning
            }
            RowLayout {
                Layout.topMargin: 4
                spacing: 12
                Primary {
                    objectName: "upgradeSorae"
                    text: "Обновить Sorae"
                    enabled: page.service.canUpgrade("sorae")
                    onClicked: review.ask("sorae")
                }
                ActionButton {
                    text: "Что нового ↗"
                    onClicked: Qt.openUrlExternally("https://github.com/tatarinovi/Sorae/commits/main/")
                }
            }
        }
    }
    component PackageRow: RowLayout {
        id: packageRow
        required property var entry
        spacing: 8
        PageText {
            Layout.fillWidth: true
            Layout.preferredWidth: 100
            text: packageRow.entry.name
            color: Tokens.text
            elide: Text.ElideMiddle
        }
        PageText {
            Layout.fillWidth: true
            Layout.preferredWidth: 165
            text: packageRow.entry.current + "  →  " + packageRow.entry.latest
            elide: Text.ElideMiddle
        }
    }
    component Group: ColumnLayout {
        id: packageGroup
        required property string sourceKey
        required property string title
        readonly property bool external: sourceKey === "aur"
        readonly property bool allowed: !external || page.service.aur
        readonly property var dataSource: allowed ? page.service.sources[sourceKey] : null
        readonly property var packages: dataSource?.items ?? []
        property bool expanded: !external
        property bool more: false
        Layout.fillWidth: true
        spacing: 0
        ActionButton {
            id: toggle
            objectName: "group-" + packageGroup.sourceKey
            Layout.fillWidth: true
            implicitHeight: 44
            text: packageGroup.title
            trailingGlyph: packageGroup.expanded ? "up" : "down"
            onClicked: packageGroup.expanded = !packageGroup.expanded
            contentItem: RowLayout {
                spacing: 9
                Glyph { kind: packageGroup.external ? "folder" : "workspace" }
                PageText { heading: true; text: packageGroup.title }
                PageText { visible: !packageGroup.external; text: "pacman" }
                Rectangle {
                    visible: packageGroup.packages.length > 0
                    implicitWidth: countLabel.implicitWidth + 14
                    implicitHeight: countLabel.implicitHeight + 3
                    radius: Tokens.gap
                    color: Tokens.accent
                    PageText {
                        id: countLabel
                        anchors.centerIn: parent
                        text: String(packageGroup.packages.length)
                        color: Tokens.accentInk
                        font.weight: Font.DemiBold
                    }
                }
                PageText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    text: !packageGroup.allowed ? "Выключено" : packageGroup.dataSource?.error ? "Ошибка проверки"
                        : packageGroup.dataSource?.stale && packageGroup.dataSource?.checked_at ? "Данные устарели" : packageGroup.dataSource?.state === "current" ? "Обновлений нет"
                        : !packageGroup.packages.length ? "Нет данных" : packageGroup.external ? "Требуется сборка" : ""
                    color: packageGroup.dataSource?.error ? Tokens.warning : Tokens.muted
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 33
            Layout.rightMargin: 12
            visible: packageGroup.expanded
            spacing: 4
            PageText {
                Layout.fillWidth: true
                visible: !!text
                color: Tokens.warning
                wrapMode: Text.Wrap
                text: packageGroup.dataSource?.error?.message || ""
            }
            ColumnLayout {
                Layout.fillWidth: true
                visible: packageGroup.external
                SettingToggle {
                    text: "Проверять AUR"
                    current: page.service.aur
                    enabled: !page.service.busy
                    onEdited: state => page.link.setOption("update_aur",state)
                }
                PageText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: "При проверке имена сторонних пакетов отправляются в AUR. Включайте, только если согласны. Для ручного просмотра PKGBUILD используйте интерактивную команду sorae upgrade all."
                }
            }
            ListView {
                id: packages
                visible: !!count
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(310,count * (32 + Tokens.delta))
                model: packageGroup.more ? packageGroup.packages : packageGroup.packages.slice(0,3)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                delegate: Item {
                    required property var modelData
                    width: packages.width - 8
                    height: 32 + Tokens.delta
                    Rectangle { width: parent.width; height: 1; color: Qt.alpha(Tokens.text,0.10) }
                    PackageRow {
                        anchors.fill: parent
                        entry: parent.modelData
                    }
                }
            }
            ActionButton {
                objectName: "showAll-" + packageGroup.sourceKey
                visible: packageGroup.packages.length > 3
                text: packageGroup.more ? "Свернуть список" : "Показать ещё " + (packageGroup.packages.length - 3)
                onClicked: packageGroup.more = !packageGroup.more
            }
        }
    }
    Block {
        RowLayout {
            Layout.fillWidth: true
            PageText {
                Layout.fillWidth: true
                text: "Пакеты Arch Linux"
                heading: true
                font.pixelSize: Tokens.title
                wrapMode: Text.Wrap
            }
            Primary {
                objectName: "upgradeSystem"
                text: "Обновить систему"
                enabled: page.service.canUpgrade("system") || page.service.canUpgrade("all")
                onClicked: review.ask(page.service.canUpgrade("all") ? "all" : "system")
            }
        }
        Rectangle {
            id: installCard
            objectName: "packageProgress"
            readonly property var step: page.service.progress
            readonly property bool counted: !!step?.total
            readonly property var phases: ({
                prepare: ["workspace", "Подготовка обновления"],
                auth: ["shield", "Подтвердите права в окне polkit"],
                sync: ["reset", "Синхронизация репозиториев"],
                download: ["cloud", "Загрузка пакетов"],
                build: ["code", "Сборка пакетов AUR"],
                install: ["workspace", "Установка пакетов"],
                hooks: ["settings", "Завершение установки"]
            })
            readonly property var stage: phases[step?.phase ?? "prepare"]
            visible: !!step
            Layout.fillWidth: true
            implicitHeight: details.implicitHeight + 26
            color: Qt.alpha(Tokens.accent, 0.085)
            radius: Tokens.radius
            ColumnLayout {
                id: details
                anchors.fill: parent
                anchors.margins: 13
                spacing: 11
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 9
                    Glyph { kind: installCard.stage[0]; ink: Tokens.accent; size: 18 }
                    PageText {
                        objectName: "upgradePhase"
                        text: installCard.stage[1]
                        heading: true
                        font.pixelSize: Tokens.body
                    }
                    PageText {
                        objectName: "upgradePackage"
                        Layout.fillWidth: true
                        elide: Text.ElideMiddle
                        text: installCard.step?.name ?? ""
                    }
                    PageText {
                        objectName: "upgradeCount"
                        visible: installCard.counted
                        text: !installCard.counted ? "" : installCard.step.percent ? installCard.step.current + "%" : installCard.step.current + " из " + installCard.step.total
                        color: Tokens.accent
                        font.family: Tokens.numberFont
                        font.weight: Font.Medium
                        font.features: ({"tnum":1})
                    }
                }
                Rectangle {
                    id: track
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: 3
                    color: Qt.alpha(Tokens.accent, 0.17)
                    Rectangle {
                        objectName: "upgradeFill"
                        property real portion: installCard.counted ? installCard.step.current / installCard.step.total : 0
                        width: track.width * portion
                        height: track.height
                        radius: track.radius
                        color: Tokens.accent
                        visible: installCard.counted
                        Behavior on portion {
                            enabled: installCard.counted
                            NumberAnimation { duration: Tokens.fade; easing.type: Easing.OutQuad }
                        }
                    }
                    Rectangle {
                        visible: !installCard.counted
                        width: track.width * 0.28
                        height: track.height
                        radius: track.radius
                        color: Tokens.accent
                        property real fraction: 0
                        x: (track.width - width) * (Tokens.reducedMotion ? 0.5 : fraction)
                        SequentialAnimation on fraction {
                            running: installCard.visible && !installCard.counted && !Tokens.reducedMotion
                            loops: Animation.Infinite
                            NumberAnimation { from: 0; to: 1; duration: 880; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 1; to: 0; duration: 880; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }
        }
        Group { sourceKey: "pacman"; title: "Репозитории" }
        Group { sourceKey: "aur"; title: "AUR" }
    }
    Block {
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Glyph { kind: "clock" }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                PageText { Layout.fillWidth: true; text: "Проверять обновления"; heading: true; wrapMode: Text.Wrap }
                PageText { Layout.fillWidth: true; text: "Установка только вручную"; wrapMode: Text.Wrap }
            }
            ActionButton {
                id: period
                objectName: "updatePeriod"
                trailingGlyph: "down"
                text: page.labels[page.periods.indexOf(page.service.hours)] ?? "Вручную"
                enabled: page.service.enabled
                onClicked: menu.open()
                Popup {
                    id: menu
                    width: Math.max(period.width, choices.implicitWidth + 12)
                    x: period.width - width
                    y: -height - 4
                    padding: 6
                    margins: 8
                    background: PopupSurface {}
                    contentItem: ColumnLayout {
                        id: choices
                        spacing: 3
                        Repeater {
                            model: page.labels
                            ActionButton {
                                required property int index
                                required property string modelData
                                text: modelData
                                Layout.fillWidth: true
                                selected: page.periods[index] === page.service.hours
                                onClicked: {
                                    menu.close();
                                    page.link.setOption("update_interval_hours",page.periods[index]);
                                }
                            }
                        }
                    }
                }
            }
            ResetButton {
                field: "Проверять обновления"
                enabled: page.service.hours > 0
                hint: "Вручную"
                onClicked: page.link.setOption("update_interval_hours",0)
            }
        }
    }
}
