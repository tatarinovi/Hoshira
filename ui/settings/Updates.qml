pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property UpdateService service: link.updates
    readonly property var shell: service.sources.hoshira
    readonly property var periods: [0,6,12,24]
    readonly property var labels: [Tr.t("common.manual"), Tr.t("updates.everySixHours"), Tr.t("updates.everyTwelveHours"), Tr.t("common.daily")]
    readonly property string shellState: ({
        current: Tr.t("updates.currentVersion"), available: Tr.t("updates.availableUpdate"),
        local_ahead: Tr.t("updates.newerLocalVersion"), diverged: Tr.t("updates.history"),
        different: Tr.t("updates.checkHistory"), error: Tr.t("updates.error")
    })[shell?.state] ?? Tr.t("common.noData")
    spacing: 16
    Component.onCompleted: service.inspect()
    Connections {
        target: page.service
        function onSourcesChanged(): void { review.close(); }
        function onAurChanged(): void { review.close(); }
        function onBusyChanged(): void { if (page.service.busy) review.close(); }
    }
    PageText {
        visible: !!text
        text: page.service.issue || page.service.note
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: page.service.issue ? Tokens.warning : Tokens.text
    }
    SettingsGroup {
        heading: Tr.t("display.shell")
        icon: "home"
        Popup {
            id: review
            objectName: "upgradeReview"
            parent: Overlay.overlay
            anchors.centerIn: parent
            modal: true
            focus: true
            implicitWidth: Math.min(540, parent.width - 32)
            padding: 16
            property string target: ""
            property bool allowAur: false
            onTargetChanged: allowAur = false
            readonly property bool isShell: target === "hoshira"
            readonly property var rows: isShell ? [] : (page.service.sources.pacman?.items ?? [])
                .concat(target === "all" ? page.service.sources.aur?.items ?? [] : [])
            function ask(kind: string): void {
                allowAur = false;
                target = kind;
                open();
            }
            background: PopupSurface {}
            contentItem: ColumnLayout {
                spacing: 8
                PageText { heading: true; text: review.isShell ? Tr.t("updates.updateHoshira") : Tr.t("updates.update") }
                PageText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: review.isShell
                        ? Tr.t("updates.hoshiraMainCore")
                        : Tr.t("updates.packageCount") + review.rows.length + Tr.t("updates.listAutomatic") + (review.target === "all" ? Tr.t("updates.aurPolkit") : "")
                }
                SettingToggle {
                    visible: !review.isShell && page.service.canUpgrade("all") && page.service.canUpgrade("system")
                    objectName: "includeAur"
                    text: Tr.t("updates.enableAur")
                    current: review.target === "all"
                    onEdited: state => review.target = state ? "all" : "system"
                }
                PageText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: Tokens.accent
                    text: review.isShell ? "main  ·  " + (page.shell?.current || "").slice(0,9) + " → " + (page.shell?.latest || "").slice(0,9)
                        : review.target === "all" ? Tr.t("updates.aurParuPolkit") : Tr.t("updates.pacmanPolkit")
                }
                ListView {
                    id: reviewList
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min((review.parent?.height ?? 0) < 600 ? 72 : 144, count * (32 + Tokens.delta))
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
                    text: Tr.t("updates.aurWithoutPkgbuild")
                    current: review.allowAur
                    onEdited: state => review.allowAur = state
                }
                PageText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    visible: review.target === "all"
                    text: Tr.t("updates.pkgbuildHoshiraUpgradeAll")
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    ActionButton { objectName: "cancelUpgrade"; text: Tr.t("common.cancel"); onClicked: review.close() }
                    ActionButton {
                        selected: enabled
                        objectName: "confirmUpgrade"
                        text: Tr.t("common.refresh")
                        enabled: page.service.canUpgrade(review.target) && (review.target !== "all" || review.allowAur)
                        onClicked: {
                            review.close();
                            page.service.upgrade(review.target,review.allowAur);
                        }
                    }
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "main · " + page.shellState + (page.shell?.stale && page.shell?.checked_at ? Tr.t("updates.staleSuffix") : "")
        }
        PageText {
            visible: !!text
            Layout.fillWidth: true
            text: page.shell?.error?.message ?? ""
            wrapMode: Text.Wrap
            color: Tokens.warning
        }
        RowLayout {
            spacing: 8
            ActionButton {
                objectName: "upgradeHoshira"
                text: Tr.t("updates.refreshHoshira")
                enabled: page.service.canUpgrade("hoshira")
                selected: enabled
                onClicked: review.ask("hoshira")
            }
            ActionButton {
                text: Tr.t("updates.new")
                trailingGlyph: "browser"
                onClicked: Qt.openUrlExternally("https://github.com/tatarinovi/Hoshira/commits/main/")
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
        visible: !external || page.service.aur
        readonly property var dataSource: page.service.sources[sourceKey]
        readonly property var packages: dataSource?.items ?? []
        property bool expanded: !external
        property bool more: false
        Layout.fillWidth: true
        spacing: 4
        ActionButton {
            id: toggle
            objectName: "group-" + packageGroup.sourceKey
            Layout.fillWidth: true
            implicitHeight: 44
            text: packageGroup.title
            trailingGlyph: packageGroup.expanded ? "up" : "down"
            onClicked: packageGroup.expanded = !packageGroup.expanded
            contentItem: RowLayout {
                spacing: 8
                PageText {
                    text: packageGroup.title
                    font.pixelSize: Tokens.body
                    font.weight: Font.Medium
                    color: Tokens.text
                }
                PageText {
                    visible: packageGroup.packages.length > 0
                    text: "· " + packageGroup.packages.length
                    font.family: Tokens.numberFont
                    font.features: ({"tnum":1})
                }
                PageText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    text: packageGroup.dataSource?.error ? Tr.t("updates.error")
                        : packageGroup.dataSource?.stale && packageGroup.dataSource?.checked_at ? Tr.t("updates.stale") : packageGroup.dataSource?.state === "current" ? Tr.t("updates.upToDate")
                        : !packageGroup.packages.length ? Tr.t("common.noData") : packageGroup.external ? Tr.t("updates.needsBuild") : ""
                    color: packageGroup.dataSource?.error ? Tokens.warning : Tokens.muted
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 12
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
            ListView {
                id: packages
                visible: !!count
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(312,count * (32 + Tokens.delta))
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
                text: packageGroup.more ? Tr.t("updates.collapseList") : Tr.t("updates.show") + (packageGroup.packages.length - 3)
                onClicked: packageGroup.more = !packageGroup.more
            }
        }
    }
    SettingsGroup {
        heading: Tr.t("common.archLinux")
        icon: "workspace"
        Rectangle {
            id: installCard
            objectName: "packageProgress"
            readonly property var step: page.service.progress
            readonly property bool counted: !!step?.total
            readonly property var phases: ({
                prepare: ["workspace", Tr.t("updates.preparing")],
                auth: ["shield", Tr.t("updates.shield")],
                sync: ["reset", Tr.t("updates.reset")],
                download: ["cloud", Tr.t("updates.cloud")],
                build: ["code", Tr.t("updates.code")],
                install: ["workspace", Tr.t("updates.installing")],
                hooks: ["settings", Tr.t("updates.settings")]
            })
            readonly property var stage: phases[step?.phase ?? "prepare"]
            visible: !!step
            Layout.fillWidth: true
            implicitHeight: details.implicitHeight + 24
            color: Tokens.expressive ? Tokens.primaryContainer : Qt.alpha(Tokens.accent, 0.085)
            radius: Tokens.radius
            ColumnLayout {
                id: details
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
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
                        text: !installCard.counted ? "" : installCard.step.percent ? installCard.step.current + "%" : installCard.step.current + Tr.t("common.of") + installCard.step.total
                        color: Tokens.accent
                        font.family: Tokens.numberFont
                        font.weight: Font.Medium
                        font.features: ({"tnum":1})
                    }
                }
                UpdateProgress {
                    Layout.fillWidth: true
                    step: installCard.step
                }
            }
        }
        Group { sourceKey: "pacman"; title: Tr.t("updates.repositories") }
        Group { sourceKey: "aur"; title: Tr.t("display.aur") }
        ActionButton {
            objectName: "upgradeSystem"
            text: Tr.t("updates.refreshSystem")
            enabled: page.service.canUpgrade("system") || page.service.canUpgrade("all")
            selected: enabled
            onClicked: review.ask(page.service.canUpgrade("all") ? "all" : "system")
        }
    }
    SettingsGroup {
        heading: Tr.t("common.updates")
        icon: "clock"
        description: page.service.hours ? Tr.t("updates.installOnlyManual") : ""
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            PageText {
                Layout.fillWidth: true
                text: Tr.t("updates.interval")
                color: Tokens.text
                font.pixelSize: Tokens.body
                wrapMode: Text.Wrap
            }
            ActionButton {
                id: period
                objectName: "updatePeriod"
                trailingGlyph: "down"
                text: page.labels[page.periods.indexOf(page.service.hours)] ?? Tr.t("common.manual")
                Accessible.name: Tr.t("updates.updates") + text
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
                        spacing: 4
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
                field: Tr.t("common.updates")
                enabled: page.service.hours > 0
                hint: Tr.t("common.manual")
                onClicked: page.link.setOption("update_interval_hours",0)
            }
        }
        SettingToggle {
            text: Tr.t("common.aur")
            current: page.service.aur
            enabled: page.service.enabled && !page.service.busy
            onEdited: state => page.link.setOption("update_aur",state)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("updates.aur")
        }
    }
}
