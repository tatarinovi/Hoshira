pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../services"
import "IslandCards.js" as Cards

ColumnLayout {
    id: pane
    required property Notices notifications
    required property var entries
    property bool reducedMotion: Tokens.reducedMotion
    signal back()
    spacing: Tokens.gap
    RowLayout {
        ActionButton { text: Tr.t("common.back"); onClicked: pane.back() }
        IslandLabel { text: Tr.t("taskPane.operations"); font.pixelSize: Tokens.subtitle }
    }
    ListView {
        id: tasks
        objectName: "islandTasks"
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: Tokens.gap
        // Keep the visible rows (and the scroll position) while a script advances.
        model: pane.entries.length
        IslandLabel {
            anchors.centerIn: parent
            visible: tasks.count === 0
            color: Tokens.muted
            text: Tr.t("taskPane.noOperations")
        }
        delegate: IslandCard {
            id: row
            required property int index
            readonly property var entry: pane.entries[index]
            readonly property var notice: entry?.notice
            color: Tokens.surface
            width: tasks.width
            height: content.implicitHeight + 24
            ColumnLayout {
                id: content
                width: Math.max(0, parent.width - 24)
                anchors.centerIn: parent
                spacing: 6
                RowLayout {
                    IslandLabel {
                        Layout.fillWidth: true
                        objectName: "taskTitle"
                        text: row.entry?.title || row.notice?.summary || row.entry?.sender || ""
                        font.pixelSize: Tokens.body
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    IslandLabel {
                        text: Number.isInteger(row.entry?.percent) ? row.entry.percent + " %" : Tr.t("assistantSteps.inProgress")
                        color: Tokens.accent
                        font.family: Tokens.numberFont
                    }
                }
                UpdateProgress {
                    Layout.fillWidth: true
                    implicitHeight: 5
                    color: Tokens.track
                    step: Cards.taskStep(row.entry)
                    reducedMotion: pane.reducedMotion
                }
                IslandLabel {
                    Layout.fillWidth: true
                    color: Tokens.muted
                    text: [row.entry?.sender, row.entry?.detail || row.notice?.body].filter(Boolean).join(" · ")
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                Flow {
                    id: actions
                    Layout.fillWidth: true
                    visible: buttons.count > 0
                    spacing: 5
                    Repeater {
                        id: buttons
                        model: row.notice?.actions ?? []
                        ActionButton {
                            required property var modelData
                            text: modelData?.text || Tr.t("common.open")
                            width: Math.min(implicitWidth, actions.width)
                            onClicked: {
                                const key = row.entry?.key;
                                if (modelData && pane.notifications.live[key]?.notice === row.notice)
                                    pane.notifications.invoke(key, modelData);
                            }
                        }
                    }
                }
            }
        }
    }
}
