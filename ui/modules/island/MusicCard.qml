// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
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
    readonly property bool playing: !!player?.isPlaying
    readonly property var track: usingYandex && yandex?.connected ? yandex.snapshot : null
    readonly property bool popupOpen: sourceMenu.visible
    property real expansion: 1
    readonly property bool compact: expansion === 0
    readonly property real space: Math.min(1, Math.max(0, (height - 195) / 70))
    readonly property real details: Math.min(1, Math.max(0, (expansion - 0.55) / 0.45))
    function interpolate(small: real, large: real): real {
        return small + (large - small) * expansion;
    }
    readonly property bool interacting: !compact && (popupOpen || seek.pressed || playButton.down)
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
    readonly property bool seekable: positionKnown && trackDuration > 0 &&
        (usingYandex ? !!track?.title && !track.streamActive && !track.loading : !!player?.canSeek)
    function timeLabel(seconds) {
        const value = Math.floor(Math.max(0, seconds));
        return Math.floor(value / 60) + ":" + String(value % 60).padStart(2, "0");
    }
    AlbumBackdrop {
        anchors.fill: parent
        source: root.player?.trackArtUrl || ""
        radius: Tokens.expressive ? Tokens.corner(22) : Tokens.radius
        rightCorner: Tokens.expressive ? Tokens.corner(9) : radius
        fill: Tokens.expressive ? Tokens.primaryContainer : Tokens.surface
    }
    Item {
        anchors.fill: parent
        RowLayout {
            id: header
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 12 + 4 * root.space
                topMargin: Tokens.expressive ? 4 + 9 * root.space : 8 + 6 * root.space
            }
            height: Tokens.expressive ? 32 : 24 + 6 * root.space
            spacing: 7
            Item {
                property real reveal: root.playing ? 1 : 0
                Behavior on reveal { NumberAnimation { duration: Tokens.musicMotion; easing.type: Easing.InOutSine } }
                implicitWidth: 18 * reveal
                implicitHeight: 18
                Layout.rightMargin: (reveal - 1) * header.spacing
                visible: reveal > 0
                opacity: reveal
                scale: reveal
                transformOrigin: Item.Left
                Repeater {
                    model: [7, 13, 5, 15, 9]
                    delegate: Rectangle {
                        id: bar
                        required property int index
                        required property int modelData
                        x: index * 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2
                        height: modelData
                        radius: 1
                        color: Tokens.accent
                        SequentialAnimation on height {
                            loops: Animation.Infinite
                            running: bar.visible && !Tokens.reducedMotion
                            NumberAnimation { to: 4; duration: 240 + bar.index * 27; easing.type: Easing.InOutSine }
                            NumberAnimation { to: bar.modelData; duration: 320; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }
            IslandLabel {
                objectName: "musicHeading"
                text: root.playing ? Tr.t("musicCard.now") : root.player?.trackTitle ? Tr.t("common.pause") : Tr.t("common.music")
                font.pixelSize: Tokens.label
                color: root.playing ? Tokens.accent : Tokens.muted
                Layout.fillWidth: true
                lineHeight: 1
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
            AbstractButton {
                id: sourceButton
                HoverHandler { enabled: sourceButton.enabled; cursorShape: Qt.PointingHandCursor }
                objectName: "musicSourceButton"
                visible: root.sources.length > 0
                text: root.player?.identity || Tr.t("musicCard.sources")
                Layout.maximumWidth: header.width * 0.51
                implicitWidth: Math.min(162, contentItem.implicitWidth)
                implicitHeight: header.height
                focusPolicy: Qt.StrongFocus
                hoverEnabled: true
                Accessible.name: Tr.t("musicCard.sourceMusic") + text
                Accessible.description: Tr.t("musicCard.chooseActivePlayer")
                onClicked: sourceMenu.open()
                background: Rectangle {
                    radius: Tokens.expressive ? Tokens.corner(sourceButton.down || sourceMenu.visible ? 8 : height / 2) : Tokens.corner(Tokens.gap)
                    Behavior on radius {
                        enabled: Tokens.expressive && !Tokens.reducedMotion
                        SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: 0.1 }
                    }
                    property real stateOpacity: sourceButton.down || sourceButton.visualFocus ? .10 : sourceButton.hovered ? .08 : 0
                    Behavior on stateOpacity {
                        enabled: Tokens.expressive && !Tokens.reducedMotion
                        NumberAnimation { duration: Tokens.effectFast }
                    }
                    color: Tokens.expressive ? Qt.tint(sourceMenu.visible ? Tokens.secondaryContainer : Tokens.surfaceHigh,
                        Qt.alpha(sourceMenu.visible ? Tokens.secondaryContainerInk : Tokens.text, stateOpacity))
                        : sourceMenu.opened ? Qt.alpha(Tokens.accent, 0.16) : sourceButton.hovered ? Qt.alpha(Tokens.hover, 0.6) : Qt.alpha(Tokens.panel, 0.2)
                    border.width: sourceButton.visualFocus ? (Tokens.expressive ? 2 : 1) : 0
                    border.color: Tokens.accent
                }
                contentItem: Item {
                    implicitWidth: sourceLabel.implicitWidth + 38
                    IslandLabel {
                        id: sourceLabel
                        objectName: "musicSourceLabel"

                        anchors {
                            left: parent.left
                            right: sourceChevron.left
                            top: parent.top
                            bottom: parent.bottom
                            leftMargin: 10
                            rightMargin: 6
                        }
                        text: sourceButton.text
                        font.pixelSize: Tokens.caption
                        color: Tokens.expressive
                            ? (sourceMenu.visible ? Tokens.secondaryContainerInk : Tokens.text)
                            : (sourceMenu.opened ? Tokens.accent : Tokens.text)
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        verticalAlignment: Text.AlignVCenter
                    }
                    MusicTransportIcon {
                        id: sourceChevron
                        objectName: "musicSourceChevron"
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            rightMargin: 10
                        }
                        width: 12
                        height: 12
                        stroke: 1.7
                        name: !Tokens.expressive && sourceMenu.opened ? "chevronUp" : "chevronDown"
                        rotation: Tokens.expressive && sourceMenu.visible ? 180 : 0
                        Behavior on rotation {
                            enabled: Tokens.expressive && !Tokens.reducedMotion
                            SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: 0.2 }
                        }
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
                            duration: Tokens.reducedMotion ? 0 : Tokens.expressive ? Tokens.effectFast : Tokens.motion
                        }
                    }
                    exit: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 1
                            to: 0
                            duration: Tokens.reducedMotion ? 0 : Tokens.expressive ? Tokens.effectFast : Tokens.motion
                        }
                    }
                    Instantiator {
                        model: root.sources
                        delegate: MenuItem {
                            id: sourceItem
                            HoverHandler { enabled: sourceItem.enabled; cursorShape: Qt.PointingHandCursor }
                            required property var modelData
                            objectName: modelData === root.yandex?.player ? "chooseYandex" : "chooseMpris"
                            text: modelData.identity || Tr.t("common.player")
                            checkable: true
                            checked: root.player === modelData
                            implicitHeight: modelData.trackTitle ? 54 : Tokens.expressive ? 44 : 36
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
                                radius: Tokens.expressive ? Tokens.corner(sourceItem.down ? 8 : sourceItem.checked ? 24 : 12) : Tokens.corner(Tokens.gap)
                                Behavior on radius {
                                    enabled: Tokens.expressive && !Tokens.reducedMotion
                                    SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: 0.1 }
                                }
                                color: Tokens.expressive ? Qt.tint(sourceItem.checked ? Tokens.secondaryContainer : "transparent",
                                    Qt.alpha(sourceItem.checked ? Tokens.secondaryContainerInk : Tokens.text,
                                        sourceItem.down || sourceItem.visualFocus ? .10 : sourceItem.highlighted ? .08 : 0))
                                    : sourceItem.checked ? Qt.alpha(Tokens.accent, sourceItem.highlighted ? 0.24 : 0.14) : sourceItem.highlighted ? Qt.alpha(Tokens.text, 0.08) : "transparent"
                                border.width: sourceItem.visualFocus ? (Tokens.expressive ? 2 : 1) : 0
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
                                        color: sourceItem.checked ? (Tokens.expressive ? Tokens.secondaryContainerInk : Tokens.accent) : Tokens.text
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
                bottom: parent.bottom
                left: parent.left
                right: parent.right
                leftMargin: root.interpolate(12, root.width < 320 ? 16 : 20)
                rightMargin: root.interpolate(root.player?.canTogglePlaying ? 58 : 12, content.anchors.leftMargin)
                topMargin: 8
                bottomMargin: root.interpolate(12, controls.height + 40 + 10 * root.space)
            }
            clip: true
            RowLayout {
                anchors.fill: parent
                spacing: root.interpolate(12, root.width < 320 ? 12 : 16)
                CardBackdrop {
                    objectName: "musicCover"
                    radius: Tokens.expressive ? Math.min(width / 2, Tokens.corner(width / 2)) : Tokens.radius
                    implicitWidth: Math.max(0, Math.min(content.height,
                        root.interpolate(52, Math.min(120, content.width * 0.38, content.width - 180))))
                    implicitHeight: implicitWidth
                    visible: implicitWidth > 0
                    opacity: Math.min(1, implicitWidth / 48)
                    fill: Tokens.hover
                    AlbumArt {
                        id: cover
                        anchors.fill: parent
                        requestedSource: root.player?.trackArtUrl || ""
                        visible: ready
                    }
                    MusicWave { anchors.fill: parent; visible: !cover.ready }
                    YandexIcon {
                        anchors.centerIn: parent
                        kind: "music"
                        ink: Tokens.accent
                        size: Math.min(40, parent.height / 2)
                        visible: !cover.ready
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    MarqueeText {
                        objectName: "musicTrackTitle"
                        Layout.fillWidth: true
                        Layout.preferredHeight: font.pixelSize + 8
                        text: root.player?.trackTitle || (root.usingYandex ? Tr.t("common.yandexMusic") : root.player ? Tr.t("common.withoutNames") : Tr.t("musicCard.pause"))
                        ink: Tokens.expressive ? Tokens.primaryContainerInk : Tokens.text
                        font.family: Tokens.headingFont
                        font.weight: Font.DemiBold
                        font.pixelSize: Math.round(root.interpolate(Tokens.subtitle, Tokens.title + 2))
                        font.letterSpacing: -0.35
                        active: root.visible
                    }
                    IslandLabel {
                        Layout.fillWidth: true
                        text: root.usingYandex && !root.player?.trackTitle ? Tr.t("musicCard.open") : root.player ? root.player.trackArtist || "" : Tr.t("common.noPlayback")
                        visible: !!text
                        color: Tokens.muted
                        font.pixelSize: Math.round(root.interpolate(Tokens.label, Tokens.body))
                        lineHeight: 1
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }
                    IslandLabel {
                        objectName: "musicAlbum"
                        Layout.fillWidth: true
                        text: root.player?.trackAlbum || ""
                        visible: !!text && text !== root.player?.trackTitle && opacity > 0
                        opacity: root.details * Math.max(0, Math.min(1, (content.height - 76) / 14))
                        Layout.preferredHeight: implicitHeight * opacity
                        color: Tokens.muted
                        font.pixelSize: Tokens.caption
                        lineHeight: 1
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }
                }
            }
        }
        RowLayout {
            id: timeline
            opacity: root.details
            visible: opacity > 0
            enabled: opacity > 0.5
            anchors {
                left: parent.left
                right: parent.right
                bottom: controls.top
                leftMargin: 16
                rightMargin: 16
                bottomMargin: 4 * root.space
            }
            height: 24
            spacing: 6
            IslandLabel {
                text: root.positionKnown ? root.timeLabel(seek.pressed ? seek.value : root.trackPosition) : "—:—"
                font.pixelSize: Tokens.caption
                color: Tokens.muted
                font.family: Tokens.numberFont
                font.features: { "tnum": 1 }
                wrapMode: Text.NoWrap
                lineHeight: 1
            }
            LevelSlider {
                id: seek
                objectName: "musicTrackProgress"
                Layout.fillWidth: true
                Layout.minimumWidth: 24
                Layout.preferredWidth: 80
                implicitHeight: 24
                horizontalPadding: 5
                enabled: root.seekable
                opacity: root.positionKnown ? 1 : 0.4
                to: Math.max(1, root.trackDuration)
                value: root.positionKnown ? Math.min(to, Math.max(0, root.trackPosition)) : 0
                Accessible.name: Tr.t("common.trackPosition")
                HoverHandler { enabled: seek.enabled; cursorShape: Qt.PointingHandCursor }
                property bool seeking: false
                function commit(): void {
                    if (!root.seekable) return;
                    if (root.usingYandex)
                        root.yandex.send({command:"seek", value:Math.round(value)});
                    else
                        root.player.position = value;
                }
                onMoved: {
                    if (pressed) seeking = true;
                    else commit();
                }
                onPressedChanged: if (!pressed && seeking) {
                    seeking = false;
                    commit();
                }
                background: Rectangle {
                    x: seek.leftPadding
                    y: (seek.height - height) / 2
                    width: seek.availableWidth
                    height: Tokens.expressive ? 8 : 3
                    radius: height / 2
                    color: Tokens.divider
                    Rectangle {
                        height: parent.height
                        width: parent.width * seek.visualPosition
                        radius: parent.radius
                        color: Tokens.accent
                    }
                }
                handle: Rectangle {
                    x: seek.leftPadding + seek.visualPosition * (seek.availableWidth - width)
                    y: (seek.height - height) / 2
                    implicitWidth: Tokens.expressive ? (seek.pressed ? 3 : 5) : seek.pressed || seek.hovered ? 12 : 9
                    implicitHeight: Tokens.expressive ? 18 : implicitWidth
                    radius: width / 2
                    color: seek.pressed || seek.visualFocus ? Tokens.text : Tokens.accent
                    visible: seek.enabled
                }
            }
            IslandLabel {
                text: root.trackDuration > 0 ? root.timeLabel(root.trackDuration) : "—:—"
                font.pixelSize: Tokens.caption
                color: Tokens.muted
                font.family: Tokens.numberFont
                font.features: { "tnum": 1 }
                wrapMode: Text.NoWrap
                lineHeight: 1
            }
        }
        Item {
            id: controls
            objectName: "musicControls"
            opacity: root.player?.canTogglePlaying ? 1 : root.details
            visible: opacity > 0
            readonly property real rowOpacity: Math.max(0, (root.expansion - 0.7) / 0.3)
            anchors {
                right: parent.right
                bottom: parent.bottom
                margins: root.interpolate(12, 8 + 6 * root.space)
                bottomMargin: root.interpolate(21 + 1.5 * Math.max(0, Tokens.delta), 8 + 6 * root.space)
            }
            width: parent.width - 2 * anchors.margins
            height: 34 + 8 * root.space
            YandexShare {
                objectName: "cardShare"
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                flat: true
                track: controls.width >= 200 && controls.rowOpacity > 0 ? root.track : null
                enabled: controls.rowOpacity > 0.5
                opacity: controls.rowOpacity
            }
            Row {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: (controls.width - playButton.width) / 2 * (1 - root.expansion)
                spacing: Tokens.expressive || root.width < 280 ? 4 : 12
                YandexButton {
                    anchors.verticalCenter: parent.verticalCenter
                    symbol: "previousTrack"
                    visible: controls.rowOpacity > 0
                    opacity: controls.rowOpacity * (enabled ? 1 : 0.4)
                    flat: !Tokens.expressive
                    text: Tr.t("common.previousTrack")
                    enabled: !!root.player?.canGoPrevious
                    onClicked: root.player.previous()
                }
                YandexButton {
                    id: playButton
                    objectName: "cardToggle"
                    width: controls.height + (Tokens.expressive ? Math.min(24, Math.max(0, controls.width - 252)) * controls.rowOpacity : 0)
                    height: controls.height
                    symbol: root.playing ? "pause" : "play"
                    text: root.playing ? Tr.t("common.pauseAction") : Tr.t("common.play")
                    accent: true
                    enabled: !!root.player?.canTogglePlaying
                    onClicked: root.player.togglePlaying()
                    background: HoverFill {
                        radius: Tokens.corner(Tokens.expressive && playButton.down ? 9 : height / 2)
                        Behavior on radius {
                            enabled: Tokens.expressive && !Tokens.reducedMotion
                            SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: .1 }
                        }
                        targetColor: Tokens.expressive && (playButton.down || playButton.visualFocus) ? Qt.tint(Tokens.accent, Qt.alpha(Tokens.accentInk, .10)) : playButton.hovered ? Qt.tint(Tokens.accent, Qt.alpha(Tokens.accentInk, 0.10)) : Tokens.accent
                        border.width: playButton.visualFocus ? 2 : 0
                        border.color: Tokens.text
                    }
                }
                YandexButton {
                    anchors.verticalCenter: parent.verticalCenter
                    symbol: "nextTrack"
                    visible: controls.rowOpacity > 0
                    opacity: controls.rowOpacity * (enabled ? 1 : 0.4)
                    flat: !Tokens.expressive
                    text: Tr.t("common.nextTrack")
                    enabled: !!root.player?.canGoNext
                    onClicked: root.player.next()
                }
            }
            YandexButton {
                objectName: "cardLike"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: controls.rowOpacity > 0 && controls.width >= 200 && !!root.track?.title && !root.track.streamActive && !root.track.loading
                opacity: controls.rowOpacity
                enabled: controls.rowOpacity > 0.5
                flat: true
                symbol: "heart"
                text: root.track?.liked ? Tr.t("common.removeFavorite") : Tr.t("common.liked")
                accent: !!root.track?.liked
                onClicked: root.yandex.send({command:"like"})
            }
        }
    }
}
