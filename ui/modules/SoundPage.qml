pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: page
    required property var audio
    property int expanded: -1
    spacing: 8

    component Label: Text {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        textFormat: Text.PlainText
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.label
        color: Tokens.text
        elide: Text.ElideRight
    }
    component Percent: Label {
        required property real level
        Layout.fillWidth: false
        Layout.preferredWidth: 48 + Tokens.delta * 3
        horizontalAlignment: Text.AlignRight
        font.family: Tokens.numberFont
        font.pixelSize: Tokens.caption
        color: Tokens.muted
        text: enabled ? Math.round(level * 100) + " %" : "—"
    }
    Repeater {
        model: 2
        QuickCard {
            id: channel
            required property int index
            readonly property bool input: index === 1
            readonly property string title: input ? Tr.t("common.microphone") : Tr.t("soundPage.output")
            readonly property var node: input ? page.audio.microphone : page.audio.sink
            readonly property var devices: page.audio.audioDevices.filter(n => n.isSink !== input)
            readonly property bool available: input ? page.audio.inputAvailable : page.audio.available
            readonly property bool muted: input ? page.audio.inputMuted : page.audio.muted
            implicitHeight: controls.implicitHeight + 12
            ColumnLayout {
                id: controls
                x: 7
                y: 6
                width: parent.width - 14
                spacing: 0
                RowLayout {
                    spacing: 3
                    PanelIcon {
                        enabled: channel.available
                        glyph: channel.input ? "mic" : "sound"
                        muted: channel.muted
                        text: channel.title + (muted ? Tr.t("common.enableSuffix") : Tr.t("common.disableSuffix"))
                        onClicked: channel.input ? page.audio.toggleInput() : page.audio.toggleMuted()
                    }
                    ActionButton {
                        id: chooser
                        objectName: channel.input ? "inputChooser" : "outputChooser"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        leftPadding: 0
                        implicitHeight: 34 + Tokens.delta
                        selected: page.expanded === channel.index
                        enabled: channel.devices.length > 0
                        text: channel.node?.description || channel.node?.name || (enabled ? Tr.t("soundPage.chooseDevice") : Tr.t("soundPage.noDevices"))
                        Accessible.name: channel.title + " · " + text
                        onClicked: page.expanded = selected ? -1 : channel.index
                        Hint { showing: chooser.hovered && deviceName.truncated; text: chooser.text }
                        background: Rectangle { radius: Tokens.radius; color: chooser.hovered || chooser.visualFocus ? Tokens.hover : "transparent" }
                        contentItem: RowLayout {
                            spacing: 8
                            Label { Layout.fillWidth: false; text: channel.title; font.weight: Font.Medium }
                            Label {
                                id: deviceName
                                text: chooser.text
                                horizontalAlignment: Text.AlignRight
                                font.pixelSize: Tokens.caption
                                color: Tokens.muted
                            }
                            Glyph {
                                size: 16
                                kind: "down"
                                rotation: chooser.selected ? 180 : 0
                                Behavior on rotation { NumberAnimation { duration: Tokens.fade } }
                            }
                        }
                    }
                }
                RowLayout {
                    enabled: channel.available
                    Layout.rightMargin: 8
                    LevelSlider {
                        id: slider
                        Layout.fillWidth: true
                        Accessible.name: channel.title
                        value: channel.node?.audio?.volume ?? 0
                        opacity: !enabled || channel.muted ? 0.45 : 1
                        onMoved: channel.input ? page.audio.inputVolume(value) : page.audio.setVolume(value)
                    }
                    Percent { level: slider.value }
                }
                ListView {
                    id: choices
                    objectName: channel.input ? "inputs" : "outputs"
                    Layout.fillWidth: true
                    implicitHeight: chooser.selected ? count * (34 + Tokens.delta) : 0
                    interactive: false
                    Behavior on implicitHeight { NumberAnimation { duration: Tokens.fade; easing.type: Easing.OutCubic } }
                    clip: true
                    visible: implicitHeight > 0
                    model: channel.devices
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: ActionButton {
                        id: device
                        required property var modelData
                        width: choices.width
                        height: 34 + Tokens.delta
                        text: modelData.description || modelData.name
                        selected: modelData === channel.node
                        leadingGlyph: selected ? "check" : ""
                        Hint { showing: device.hovered; text: device.text }
                        onClicked: {
                            page.audio.selectDevice(modelData);
                            page.expanded = -1;
                        }
                    }
                }
            }
        }
    }
    QuickCard {
        implicitHeight: duckRow.implicitHeight + 8
        RowLayout {
            id: duckRow
            x: 14
            y: 4
            width: parent.width - 22
            Label {
                text: Tr.t("soundPage.soundMicrophone")
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }
            QuickSwitch {
                objectName: "micDuckingToggle"
                text: Tr.t("soundPage.soundMicrophone")
                checkedState: !!page.audio.coreLink?.micDucking
                enabled: !!page.audio.coreLink
                onClicked: page.audio.coreLink.setOption("mic_ducking", !checkedState)
            }
        }
    }
    QuickCard {
        implicitHeight: rows.implicitHeight + 20
        ColumnLayout {
            id: rows
            x: 10
            y: 10
            width: parent.width - 20
            spacing: 3
            Label {
                Layout.leftMargin: 4
                text: Tr.t("soundPage.apps")
                font.weight: Font.Medium
            }
            Label {
                Layout.leftMargin: 4
                visible: mixer.count === 0
                text: Tr.t("soundPage.nowAppSound")
                color: Tokens.muted
                wrapMode: Text.Wrap
            }
            Repeater {
                id: mixer
                model: page.audio.playbackGroups
                RowLayout {
                    id: app
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.rightMargin: 5
                    spacing: 3
                    Image {
                        id: icon
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        Layout.leftMargin: 4
                        source: app.modelData.icon
                        sourceSize: Qt.size(32, 32)
                        fillMode: Image.PreserveAspectFit
                        visible: status === Image.Ready
                    }
                    Glyph { visible: !icon.visible; kind: "music"; size: 20; ink: Tokens.accent }
                    Label {
                        id: appName
                        Layout.leftMargin: 5
                        Layout.preferredWidth: 94
                        text: app.modelData.name
                        HoverHandler { id: hover }
                        Hint { showing: hover.hovered && appName.truncated; text: app.modelData.name }
                    }
                    PanelIcon {
                        glyph: "sound"
                        muted: page.audio.groupMuted(app.modelData)
                        text: app.modelData.name + (muted ? Tr.t("common.enableSuffix") : Tr.t("common.disableSuffix"))
                        onClicked: page.audio.toggleGroupMute(app.modelData)
                    }
                    LevelSlider {
                        id: appSlider
                        Layout.fillWidth: true
                        Layout.minimumWidth: 72
                        Accessible.name: app.modelData.name
                        value: page.audio.groupVolume(app.modelData)
                        onMoved: page.audio.setGroupVolume(app.modelData, value)
                    }
                    Percent { level: appSlider.value }
                }
            }
        }
    }
}
