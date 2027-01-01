pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../services"
import "../design"
import "../modules/island"
import "../modules/island/IslandCards.js" as Cards

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    readonly property var island: prefs.island ?? ({})
    readonly property var order: island.order ?? Cards.order
    readonly property var hidden: island.hidden ?? []
    readonly property var examples: Cards.available(island, {
        date: true, weather: true, record: true, update: true,
        assistant: prefs.opencode_activity ?? true, tasks: [{key: "sample"}], track: true
    })
    readonly property var labels: ({
        date: Tr.t("common.date"), weather: Tr.t("common.weather"), record: Tr.t("common.recordingScreen"), update: Tr.t("common.packageUpdate"),
        assistant: "OpenCode", tasks: Tr.t("islandSettings.notifications"), track: Tr.t("islandSettings.music")
    })
    spacing: 16
    enabled: link.ready && !link.needsUpdate

    function edit(field: string, value: var): void {
        link.setOption("island", {[field]: value});
    }
    function move(index: int, step: int): void {
        const next = order.slice();
        next.splice(index + step, 0, next.splice(index, 1)[0]);
        edit("order", next);
    }
    function show(key: string, state: bool): void {
        if (key === "assistant") {
            link.setOption("opencode_activity", state);
            return;
        }
        edit("hidden", state ? hidden.filter(item => item !== key) : hidden.concat(key));
    }
    SettingsGroup {
        heading: Tr.t("common.islandCards")
        icon: "modules"
        description: Tr.t("islandSettings.previewPanelsOnlyAvailable")
        Rectangle {
            id: preview
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: page.examples.length ? 388 : 176
            Layout.maximumWidth: parent.width
            implicitHeight: 40
            radius: Tokens.corner(height / 2)
            color: Tokens.panel
            property int index: 0
            readonly property string key: page.examples[index] ?? ""
            readonly property var samples: ({
                date: Tr.t("common.dateSample"), weather: Tr.t("islandSettings.weatherPreview"), track: Tr.t("islandSettings.northShore"),
                record: Tr.t("islandSettings.recordingPreview"), update: Tr.t("islandSettings.installPreview"),
                assistant: "OpenCode", "task:sample": Tr.t("islandSettings.downloadPreview")
            })
            Connections {
                target: page
                function onExamplesChanged(): void {
                    preview.index = 0;
                    if (rotate.running) rotate.restart();
                }
            }
            Timer {
                id: rotate
                running: preview.visible && page.examples.length > 1
                interval: (page.island.cycle_seconds ?? 5) * 1000
                repeat: true
                onTriggered: preview.index = (preview.index + 1) % page.examples.length
            }
            Fox {
                id: fox
                x: page.examples.length ? (parent.width - width) / 2 : parent.width - width - 10
                anchors.verticalCenter: parent.verticalCenter
                active: false
                media: QtObject {
                    readonly property real cpu: 0
                    readonly property real energy: 0
                    readonly property bool monitoring: false
                    readonly property bool playing: false
                    signal beat(real strength)
                }
            }
            Text {
                width: fox.x
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignHCenter
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.body
                color: Tokens.text
                text: page.link.showSeconds ? "19:42:08" : "19:42"
            }
            Text {
                objectName: "islandExample"
                anchors.left: fox.right
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.body
                color: Tokens.accent
                text: preview.samples[preview.key] ?? ""
            }
        }
        SettingRange {
            title: Tr.t("common.switchCards")
            minimum: 2; maximum: 30; suffix: Tr.t("common.seconds")
            current: page.island.cycle_seconds ?? 5
            resetValue: 5
            onEdited: value => page.edit("cycle_seconds", Math.round(value))
        }
        RowLayout {
            PageText { Layout.fillWidth: true; text: Tr.t("islandSettings.orderShow") }
            ResetButton {
                field: Tr.t("islandSettings.orderShow")
                enabled: page.order.some((key, index) => key !== Cards.order[index])
                onClicked: page.edit("order", Cards.order)
            }
        }
        Repeater {
            model: page.order.length
            RowLayout {
                id: row
                required property int index
                readonly property string key: page.order[index] ?? ""
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: [-1, 1]
                    ActionButton {
                        id: arrow
                        required property int modelData
                        objectName: "moveCard-" + row.key + "-" + modelData
                        enabled: modelData < 0 ? row.index > 0 : row.index < page.order.length - 1
                        Accessible.name: (modelData < 0 ? Tr.t("islandSettings.moveUpPrefix") : Tr.t("islandSettings.moveDownPrefix")) + page.labels[row.key]
                        implicitWidth: 32
                        implicitHeight: 32
                        contentItem: Glyph { kind: arrow.modelData < 0 ? "up" : "down"; size: 16 }
                        onClicked: page.move(row.index, modelData)
                    }
                }
                SettingToggle {
                    text: page.labels[row.key] ?? ""
                    current: row.key === "assistant" ? (page.prefs.opencode_activity ?? true) : !page.hidden.includes(row.key)
                    resetValue: true
                    onEdited: state => page.show(row.key, state)
                }
            }
        }
        PageText {
            Layout.fillWidth: true; wrapMode: Text.Wrap;
            color: Tokens.muted
            text: Tr.t("islandSettings.opencodeAlwaysStopRecordingIsland")
        }
    }
    SettingsGroup {
        heading: Tr.t("common.player")
        icon: "music"
        SettingToggle {
            text: Tr.t("common.collapseOnPause")
            current: page.island.compact_player ?? true
            resetValue: true
            onEdited: state => page.edit("compact_player", state)
        }
        SettingRange {
            visible: page.island.compact_player ?? true
            title: Tr.t("islandSettings.duration")
            minimum: 5; maximum: 120; suffix: Tr.t("common.seconds")
            current: page.island.pause_seconds ?? 30
            resetValue: 30
            onEdited: value => page.edit("pause_seconds", Math.round(value))
        }
    }
    SettingsGroup {
        heading: Tr.t("islandSettings.controls")
        icon: "mouse"
        SettingToggle {
            text: Tr.t("common.fox")
            current: page.prefs.fox_tracking ?? true
            resetValue: true
            onEdited: state => page.link.setOption("fox_tracking",state)
        }
        SettingRange {
            title: Tr.t("common.expandDelay")
            minimum: 100; maximum: 1500; step: 50; suffix: Tr.t("common.millisecondsSuffix")
            current: page.prefs.hover_ms ?? 400
            resetValue: 400
            onEdited: number => page.link.setOption("hover_ms",Math.round(number))
        }

        SettingToggle {
            text: Tr.t("common.shelfMiddleClick")
            current: page.island.shelf_middle ?? true
            resetValue: true
            onEdited: state => page.edit("shelf_middle", state)
        }
    }
}
