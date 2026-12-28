pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../services"

ColumnLayout {
    id: pane
    required property Notices notifications
    required property var entries
    signal back()
    spacing: Tokens.gap
    RowLayout {
        ActionButton { text: "Назад"; onClicked: pane.back() }
        IslandLabel { text: "Операции"; font.pixelSize: Tokens.subtitle }
    }
    ListView {
        id: tasks
        objectName: "islandTasks"
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: Tokens.gap
        model: pane.entries
        IslandLabel {
            anchors.centerIn: parent
            visible: tasks.count === 0
            color: Tokens.muted
            text: "Нет активных операций"
        }
        delegate: IslandCard {
            id: row
            required property var modelData
            readonly property var notice: modelData?.notice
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
                        text: row.notice?.summary || row.modelData?.sender || ""
                        font.pixelSize: Tokens.body
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    IslandLabel {
                        text: (row.modelData?.percent ?? 0) + " %"
                        color: Tokens.accent
                        font.family: Tokens.numberFont
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: 3
                    color: Tokens.track
                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        width: parent.width * Math.max(0, row.modelData?.percent ?? 0) / 100
                        color: Tokens.accent
                        Behavior on width { NumberAnimation { duration: Tokens.fade } }
                    }
                }
                IslandLabel {
                    Layout.fillWidth: true
                    color: Tokens.muted
                    text: [row.modelData?.sender, row.notice?.body].filter(Boolean).join(" · ")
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
                            text: modelData?.text || "Открыть"
                            width: Math.min(implicitWidth, actions.width)
                            onClicked: {
                                const key = row.modelData?.key;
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
