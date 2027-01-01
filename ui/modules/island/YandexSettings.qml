pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

Flickable {
    id: view
    required property var media
    readonly property var service: media.yandex
    readonly property var preferences: service.snapshot.preferences ?? ({})
    readonly property bool captions: !!preferences.showBarLyrics
    readonly property int inset: width >= 500 ? 14 : 4
    clip: true
    contentWidth: width
    contentHeight: options.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}

    function change(key: string, value: string): void {
        service.send({ command: "setting", key: key, value: value });
    }

    component LabelText: IslandLabel {
        font.pixelSize: Tokens.body + 1
        font.weight: Font.DemiBold
        lineHeight: 1
    }
    component Caption: IslandLabel {
        font.pixelSize: Tokens.label
        font.weight: Font.Normal
        color: Tokens.muted
        lineHeight: 1.08
    }
    component Option: RowLayout {
        id: row
        required property string label
        required property string description
        required property string name
        required property bool active
        signal toggle()
        Layout.fillWidth: true
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            LabelText { Layout.fillWidth: true; text: row.label }
            Caption { Layout.fillWidth: true; text: row.description }
        }
        QuickSwitch {
            objectName: row.name
            text: row.label
            Accessible.description: row.description
            checkedState: row.active
            onClicked: row.toggle()
        }
    }

    ColumnLayout {
        id: options
        x: view.inset
        width: view.width - 2 * view.inset
        spacing: view.width < 420 || Tokens.delta > 0 ? 4 : 7
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            LabelText {
                text: Tr.t("common.playerSettings")
                font.family: Tokens.headingFont
                font.pixelSize: Tokens.title + 4
            }
            Caption {
                Layout.fillWidth: true
                text: view.service.snapshot.authLogin || ""
                horizontalAlignment: Text.AlignRight
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
            }
        }
        LabelText { text: Tr.t("yandexSettings.soundQuality") }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 36
            radius: Tokens.corner(Tokens.gap)
            color: Tokens.surface
            border.color: Qt.alpha(Tokens.text, 0.18)
            Row {
                anchors.fill: parent
                Repeater {
                    model: [["economy", Tr.t("common.powerSaver")], ["best", Tr.t("yandexSettings.best")], ["lossless", "Lossless"]]
                    ActionButton {
                        id: quality
                        required property var modelData
                        objectName: "musicQuality-" + modelData[0]
                        width: parent.width / 3
                        height: parent.height
                        selected: (view.preferences.audioQuality ?? "best") === modelData[0]
                        text: modelData[1]
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: selected
                        onClicked: if (!selected) view.change("audioQuality", modelData[0])
                        background: HoverFill {
                            radius: Tokens.corner(Tokens.gap)
                            targetColor: quality.selected ? Tokens.accent : quality.hovered ? Tokens.hover : "transparent"
                            border.width: quality.visualFocus ? 2 : 0
                            border.color: Tokens.text
                        }
                        contentItem: IslandLabel {
                            text: quality.text
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.pixelSize: Tokens.body + 1
                            font.weight: quality.selected ? Font.DemiBold : Font.Medium
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 11
                            wrapMode: Text.NoWrap
                            lineHeight: 1
                            color: quality.selected ? Tokens.accentInk : Tokens.text
                        }
                    }
                }
            }
        }
        Option {
            name: "autoBarLyrics"
            label: Tr.t("yandexSettings.textIsland")
            description: Tr.t("yandexSettings.show")
            active: view.captions
            onToggle: view.change("showBarLyrics", String(!active))
        }
        Option {
            name: "externalBarLyrics"
            visible: !!view.media.coreLink && view.captions
            enabled: !!view.media.coreLink?.ready && !view.media.coreLink?.needsUpdate
            label: Tr.t("yandexSettings.searchLrclibNo")
            description: Tr.t("yandexSettings.lrclibNameDuration")
            active: !!view.media.coreLink?.preferences?.lyrics_lrclib
            onToggle: view.media.coreLink.setOption("lyrics_lrclib", !active)
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Tokens.text, 0.17) }
        LabelText { text: Tr.t("yandexSettings.restoreAtLaunch") }
        Flow {
            Layout.fillWidth: true
            spacing: view.width >= 500 ? 24 : 0
            Repeater {
                model: [["restoreQueue", Tr.t("common.queue")], ["restorePosition", Tr.t("yandexSettings.position")], ["restoreVolume", Tr.t("common.volume")]]
                ActionButton {
                    id: restore
                    required property var modelData
                    objectName: modelData[0]
                    text: modelData[1]
                    selected: view.preferences[modelData[0]] ?? true
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: selected
                    implicitHeight: 32
                    implicitWidth: contentItem.implicitWidth + (view.width < 420 ? 10 : 20)
                    leftPadding: 4
                    onClicked: view.change(modelData[0], String(!selected))
                    background: HoverFill {
                        radius: Tokens.corner(Tokens.gap)
                        targetColor: restore.hovered ? Tokens.hover : "transparent"
                        border.width: restore.visualFocus ? 1 : 0
                        border.color: Tokens.accent
                    }
                    contentItem: RowLayout {
                        spacing: view.width < 420 ? 6 : 9
                        Rectangle {
                            implicitHeight: 18
                            implicitWidth: 18
                            radius: Tokens.corner(4)
                            color: restore.selected ? Tokens.accent : Tokens.surface
                            border.color: restore.selected ? Tokens.accent : Tokens.divider
                            Glyph { anchors.centerIn: parent; visible: restore.selected; kind: "check"; size: 15; ink: Tokens.accentInk; stroke: 2.5 }
                        }
                        IslandLabel { text: restore.text; font.pixelSize: Tokens.body; lineHeight: 1 }
                    }
                }
            }
        }
    }
}
