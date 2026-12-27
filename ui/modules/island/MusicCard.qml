// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Sorae on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    objectName: "musicCard"
    property var player: null
    property var players: []
    property var yandex: null
    signal showYandex()
    readonly property var sources: yandex ? [yandex.player, ...players] : players
    readonly property bool usingYandex: !!yandex?.selected
    readonly property bool popupOpen: sourceMenu.visible
    onVisibleChanged: if (!visible)
        sourceMenu.close()
    signal playerSelected(var selected)
    onPlayersChanged: {
        if (!players.length)
            sourceMenu.close();
    }
    readonly property real trackDuration: player && player.lengthSupported !== false && isFinite(Number(player.length)) ? Math.max(0, Number(player.length) || 0) : 0
    required property real trackPosition
    readonly property bool positionKnown: !!player?.positionSupported
    readonly property real trackProgress: trackDuration > 0 && positionKnown ? Math.min(1, trackPosition / trackDuration) : 0
    function timeLabel(seconds) {
        const value = Math.floor(Math.max(0, seconds));
        return Math.floor(value / 60) + ":" + String(value % 60).padStart(2, "0");
    }
    AlbumBackdrop {
        anchors.fill: parent
        source: root.player ? root.player.trackArtUrl : ""
    }
    Item {
        anchors.fill: parent
        RowLayout {
            id: header
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 12
            }
            height: 18
            spacing: 8
            IslandLabel {
                objectName: "musicHeading"

                text: "Музыка"
                font.pixelSize: 12
                color: Tokens.muted
                Layout.fillWidth: true
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
            AbstractButton {
                id: sourceButton
                HoverHandler { enabled: sourceButton.enabled; cursorShape: Qt.PointingHandCursor }
                objectName: "musicSourceButton"
                visible: root.sources.length > 0
                text: root.player?.identity || "Источники"
                Layout.maximumWidth: root.width * 0.58
                implicitWidth: Math.min(162, contentItem.implicitWidth)
                implicitHeight: 18
                focusPolicy: Qt.StrongFocus
                hoverEnabled: true
                Accessible.name: "Источник музыки: " + text
                Accessible.description: "Выбрать активный плеер"
                onClicked: sourceMenu.open()
                background: Rectangle {
                    radius: Tokens.gap
                    color: sourceMenu.opened ? Qt.alpha(Tokens.accent, 0.16) : sourceButton.hovered ? Qt.alpha(Tokens.hover, 0.6) : Qt.alpha(Tokens.panel, 0.2)
                    border.width: sourceButton.visualFocus ? 1 : 0
                    border.color: Tokens.accent
                }
                contentItem: Item {
                    implicitWidth: sourceLabel.implicitWidth + 30
                    IslandLabel {
                        id: sourceLabel

                        anchors {
                            left: parent.left
                            right: sourceChevron.left
                            top: parent.top
                            bottom: parent.bottom
                            leftMargin: 6
                            rightMargin: 4
                        }
                        text: sourceButton.text
                        font.pixelSize: 12
                        color: sourceMenu.opened ? Tokens.accent : Tokens.muted
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        verticalAlignment: Text.AlignVCenter
                    }
                    MusicTransportIcon {
                        id: sourceChevron
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            rightMargin: 6
                        }
                        width: 12
                        height: 12
                        stroke: 1.7
                        name: sourceMenu.opened ? "chevronUp" : "chevronDown"
                        ink: sourceLabel.color
                    }
                }
                Menu {
                    id: sourceMenu
                    objectName: "musicSourceMenu"
                    x: sourceButton.width - width
                    y: sourceButton.height + 8
                    width: Math.min(248, root.width - 24)
                    padding: 6
                    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
                    onOpened: currentIndex = root.sources.indexOf(root.player)
                    background: PopupSurface {}
                    enter: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Tokens.reducedMotion ? 0 : Tokens.motion
                        }
                    }
                    exit: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 1
                            to: 0
                            duration: Tokens.reducedMotion ? 0 : Tokens.motion
                        }
                    }
                    Instantiator {
                        model: root.sources
                        delegate: MenuItem {
                            id: sourceItem
                            HoverHandler { enabled: sourceItem.enabled; cursorShape: Qt.PointingHandCursor }
                            required property var modelData
                            objectName: modelData === root.yandex?.player ? "chooseYandex" : "chooseMpris"
                            text: modelData.identity || "Плеер"
                            checkable: true
                            checked: root.player === modelData
                            implicitHeight: modelData.trackTitle ? 54 : 36
                            leftPadding: 10
                            rightPadding: 10
                            topPadding: 8
                            bottomPadding: 8
                            hoverEnabled: true
                            indicator: null
                            onTriggered: {
                                sourceMenu.close();
                                if (modelData === root.yandex?.player)
                                    root.showYandex();
                                else
                                    root.playerSelected(modelData);
                            }
                            background: Rectangle {
                                radius: Tokens.gap
                                color: sourceItem.checked ? Qt.alpha(Tokens.accent, sourceItem.highlighted ? 0.24 : 0.14) : sourceItem.highlighted ? Qt.alpha(Tokens.text, 0.08) : "transparent"
                                border.width: sourceItem.visualFocus ? 1 : 0
                                border.color: Tokens.accent
                            }
                            contentItem: RowLayout {
                                spacing: 10
                                MusicTransportIcon {
                                    implicitWidth: 16
                                    implicitHeight: 16
                                    name: "music"
                                    stroke: 1.7
                                    ink: sourceItem.checked ? Tokens.accent : Tokens.muted
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    IslandLabel {
                                        Layout.fillWidth: true
                                        text: sourceItem.text
                                        font.pixelSize: 13
                                        lineHeight: 1
                                        color: sourceItem.checked ? Tokens.accent : Tokens.text
                                        wrapMode: Text.NoWrap
                                        elide: Text.ElideRight
                                    }
                                    IslandLabel {
                                        Layout.fillWidth: true
                                        visible: !!sourceItem.modelData.trackTitle
                                        text: sourceItem.modelData.trackTitle || ""
                                        font.pixelSize: 11
                                        lineHeight: 1
                                        color: Tokens.muted
                                        wrapMode: Text.NoWrap
                                        elide: Text.ElideRight
                                    }
                                }
                                MusicTransportIcon {
                                    implicitWidth: 16
                                    implicitHeight: 16
                                    name: "check"
                                    ink: Tokens.accent
                                    opacity: sourceItem.checked ? 1 : 0
                                }
                            }
                        }
                        onObjectAdded: (index, object) => sourceMenu.insertItem(index, object)
                        onObjectRemoved: (index, object) => sourceMenu.removeItem(object)
                    }
                }
            }
        }
        Item {
            id: content
            TapHandler {
                enabled: root.usingYandex
                onTapped: root.showYandex()
            }
            HoverHandler {
                enabled: root.usingYandex
                cursorShape: Qt.PointingHandCursor
            }
            anchors {
                top: header.bottom
                bottom: timeline.top
                left: parent.left
                right: parent.right
                leftMargin: 12
                rightMargin: 12
                topMargin: 8
                bottomMargin: 8
            }
            clip: true
            Item {
                id: metadata
                anchors.fill: parent
                visible: opacity > 0
                RowLayout {
                    anchors.fill: parent
                    spacing: 12
                    Rectangle {
                        objectName: "musicCover"
                        implicitWidth: Math.min(68, content.height)
                        implicitHeight: implicitWidth
                        radius: Tokens.gap
                        color: Tokens.hover
                        clip: true
                        AlbumArt {
                            id: cover
                            anchors.fill: parent
                            requestedSource: root.player ? root.player.trackArtUrl : ""
                            visible: ready
                        }
                        Glyph {
                            anchors.centerIn: parent
                            kind: "music"
                            ink: Tokens.accent
                            size: 30
                            visible: !cover.ready
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        MarqueeText {
                            objectName: "musicTrackTitle"

                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            text: root.player ? root.player.trackTitle || (root.usingYandex ? "Яндекс Музыка" : "Без названия") : "Тихая пауза"
                            ink: Tokens.text

                            font.family: Tokens.headingFont
                            font.weight: Font.Medium
                            font.pixelSize: 20
                            font.letterSpacing: -0.35
                            active: root.visible
                        }
                        IslandLabel {
                            Layout.fillWidth: true
                            text: root.usingYandex && !root.player?.trackTitle ? "Открыть медиатеку" : root.player ? root.player.trackArtist || "" : "Выберите источник музыки"
                            color: Tokens.muted
                            font.pixelSize: 12
                            lineHeight: 1
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }
                        IslandLabel {
                            objectName: "musicAlbum"
                            Layout.fillWidth: true
                            visible: !!root.player && !!root.player.trackAlbum
                            text: root.player ? root.player.trackAlbum || "" : ""
                            color: Tokens.muted
                            font.pixelSize: 11
                            lineHeight: 1
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
        RowLayout {
            id: timeline
            anchors {
                left: parent.left
                right: parent.right
                bottom: controls.top
                leftMargin: 12
                rightMargin: 12
                bottomMargin: 8
            }
            height: 14
            spacing: 8
            IslandLabel {
                text: root.positionKnown ? root.timeLabel(root.trackPosition) : "—:—"
                font.pixelSize: 11
                color: Tokens.muted
                font.family: Tokens.numberFont
                font.features: {
                    "tnum": 1
                }
                wrapMode: Text.NoWrap
            }
            Rectangle {
                objectName: "musicTrackProgress"
                Layout.fillWidth: true
                implicitHeight: 3
                radius: 1.5
                color: Qt.alpha(Tokens.text, 0.14)
                Accessible.role: Accessible.ProgressBar
                Accessible.name: "Прогресс трека"
                Accessible.description: root.positionKnown && root.trackDuration > 0 ? Math.round(root.trackProgress * 100) + "%" : "Позиция недоступна"
                Rectangle {
                    height: parent.height
                    width: parent.width * root.trackProgress
                    radius: parent.radius
                    color: Tokens.accent
                    Behavior on width {
                        NumberAnimation {
                            duration: Tokens.reducedMotion ? 0 : Tokens.motion
                            easing.type: Easing.Linear
                        }
                    }
                }
            }
            IslandLabel {
                text: root.trackDuration > 0 ? root.timeLabel(root.trackDuration) : "—:—"
                font.pixelSize: 11
                color: Tokens.muted
                font.family: Tokens.numberFont
                font.features: {
                    "tnum": 1
                }
                wrapMode: Text.NoWrap
            }
        }
        RowLayout {
            id: controls
            objectName: "musicControls"
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
                bottomMargin: 12
            }
            height: 32
            spacing: 8
            IslandAction {
                implicitWidth: 32
                implicitHeight: 32
                Accessible.name: "Предыдущий трек"
                enabled: !!root.player && root.player.canGoPrevious
                onClicked: root.player.previous()
                contentItem: Item {
                    MusicTransportIcon {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        name: "prev"
                        ink: Tokens.text
                        opacity: parent.enabled ? 1 : 0.35
                    }
                }
            }
            IslandAction {
                id: playButton
                implicitWidth: 32
                implicitHeight: 32
                Accessible.name: root.player && root.player.isPlaying ? "Приостановить" : "Воспроизвести"
                enabled: !!root.player && root.player.canTogglePlaying
                onClicked: root.player.togglePlaying()
                contentItem: Item {
                    MusicTransportIcon {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        name: root.player && root.player.isPlaying ? "pause" : "play"
                        ink: Tokens.light && (playButton.down || playButton.hovered) ? Tokens.text : Tokens.panel
                        opacity: playButton.enabled ? 1 : 0.35
                    }
                }
                background: Rectangle {
                    radius: Tokens.gap
                    color: playButton.down || playButton.hovered ? Tokens.selected : Tokens.accent
                    opacity: playButton.enabled ? 1 : 0.35
                    border.width: playButton.visualFocus ? 2 : 0
                    border.color: Tokens.text
                }
            }
            IslandAction {
                implicitWidth: 32
                implicitHeight: 32
                Accessible.name: "Следующий трек"
                enabled: !!root.player && root.player.canGoNext
                onClicked: root.player.next()
                contentItem: Item {
                    MusicTransportIcon {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        name: "next"
                        ink: Tokens.text
                        opacity: parent.enabled ? 1 : 0.35
                    }
                }
            }
        }
    }
}
