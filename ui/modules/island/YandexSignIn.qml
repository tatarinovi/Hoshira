pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../design"

Flickable {
    id: view
    required property var service
    readonly property var stateData: service.snapshot
    readonly property bool pending: service.connected && !!stateData.authPending
    readonly property bool connecting: service.connected ? !!stateData.connecting : service.loading
    readonly property bool narrow: width < 440
    clip: true
    contentWidth: width
    contentHeight: Math.max(height, form.implicitHeight)
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: form
        width: view.width
        y: Math.round((view.contentHeight - implicitHeight) / 2)
        spacing: view.narrow ? 10 : 14

        // Static line art. Only a size, connection or palette change needs a redraw.
        Canvas {
            id: wave
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(520, view.width * 0.84)
            Layout.preferredHeight: 56
            visible: view.height >= 275
            readonly property color ink: view.service.connected ? Tokens.accent : Tokens.muted
            opacity: view.service.connected ? 1 : 0.52
            onInkChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                const gradient = c.createLinearGradient(0, 0, width, 0);
                gradient.addColorStop(0, Qt.alpha(ink, 0));
                gradient.addColorStop(0.22, ink);
                gradient.addColorStop(0.76, ink);
                gradient.addColorStop(1, Qt.alpha(ink, 0));
                c.strokeStyle = gradient;
                for (let i = 0; i < 3; ++i) {
                    const sign = i === 1 ? -1 : 1;
                    const shift = i === 2 ? 0.12 : 0;
                    const h = height / 2;
                    c.beginPath();
                    c.moveTo(0, h);
                    c.bezierCurveTo(width * 0.18, h, width * (0.17 + shift), h + 34 * sign, width * (0.34 + shift), h);
                    c.bezierCurveTo(width * (0.49 + shift), h - 72 * sign, width * (0.48 + shift), h + 48 * sign, width * (0.66 + shift), h);
                    c.bezierCurveTo(width * (0.81 + shift * 0.3), h - 19 * sign, width * 0.86, h, width, h);
                    for (const stroke of [12, 6, 1.4]) {
                        c.lineWidth = stroke;
                        c.globalAlpha = (stroke > 2 ? 0.035 : 1) * (i === 0 ? 1 : 0.42);
                        c.stroke();
                    }
                }
            }
        }
        IslandLabel {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            font.family: Tokens.headingFont
            font.pixelSize: Tokens.title + (view.narrow ? 3 : 10)
            font.weight: Font.DemiBold
            lineHeight: 1.05
            text: view.connecting ? Tr.t("common.connecting") : view.service.connected ? Tr.t("yandexSignIn.input") : Tr.t("yandexSignIn.serviceUnavailable")
        }
        IslandLabel {
            objectName: "musicConnection"
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.maximumWidth: 530
            horizontalAlignment: Text.AlignHCenter
            color: Tokens.muted
            font.pixelSize: Tokens.body + 2
            font.weight: Font.Normal
            lineHeight: 1.1
            visible: !!text
            text: view.connecting ? "" : !view.service.connected
                ? view.service.startError || Tr.t("yandexSignIn.failedConnectReturn")
                : view.service.error || (view.stateData.authExpired ? Tr.t("yandexSignIn.timeActionsNew")
                    : codeButton.code ? Tr.t("yandexSignIn.enterListen")
                    : view.pending ? Tr.t("yandexSignIn.confirmationLogin") : Tr.t("yandexSignIn.loginOpen"))
        }
        GridLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: view.narrow ? 0 : 8
            columns: view.narrow ? 1 : 2
            columnSpacing: 20
            rowSpacing: 6
            visible: view.service.connected && !!codeButton.code && !view.stateData.authExpired
            ActionButton {
                id: codeButton
                objectName: "copyMusicCode"
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(view.width, 214 + 10 * Tokens.delta)
                Layout.preferredHeight: 46
                readonly property string code: String(view.stateData.authCode || "")
                onCodeChanged: copied.stop()
                text: copied.running ? Tr.t("common.copied") : code
                Accessible.name: Tr.t("yandexSignIn.copyLogin")
                trailingGlyph: copied.running ? "check" : "shot_copy"
                rightPadding: 36
                enabled: !!code
                onClicked: {
                    Quickshell.clipboardText = code;
                    copied.restart();
                }
                Timer { id: copied; interval: 1500 }
                contentItem: IslandLabel {
                    text: codeButton.text
                    font.pixelSize: Tokens.title + 2
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.NoWrap
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 12
                    lineHeight: 1
                }
            }
            ActionButton {
                id: deviceLink
                objectName: "openMusicDevice"
                Layout.alignment: Qt.AlignHCenter
                readonly property string address: "https://ya.ru/device"
                text: Tr.t("display.yandexDevice")
                Accessible.name: Tr.t("yandexSignIn.openYaRuDevice")
                onClicked: Qt.openUrlExternally(address)
                background: Item {}
                contentItem: IslandLabel {
                    text: deviceLink.text
                    font.pixelSize: Tokens.title
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: deviceLink.hovered || deviceLink.visualFocus ? Tokens.text : Tokens.accent
                    font.underline: true
                    lineHeight: 1
                }
            }
        }
        ActionButton {
            id: connect
            objectName: "connectMusic"
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: view.narrow ? 0 : 8
            Layout.preferredHeight: view.pending ? 36 : 46
            Layout.preferredWidth: Math.min(view.width, implicitWidth + (view.pending ? 12 : 58))
            enabled: !view.service.loading && !view.connecting
            visible: !view.connecting
            text: !view.service.connected ? Tr.t("yandexSignIn.start") : view.pending ? Tr.t("common.cancel") : Tr.t("yandexSignIn.get")
            onClicked: {
                if (!view.service.connected) view.service.startServer();
                else view.service.send({ command: view.pending ? "auth_cancel" : "auth" });
            }
            background: HoverFill {
                radius: Tokens.radius
                targetColor: view.pending ? (connect.hovered ? Tokens.hover : "transparent")
                    : connect.hovered ? Qt.tint(Tokens.accent, Qt.alpha(Tokens.accentInk, 0.08)) : Tokens.accent
                border.width: connect.visualFocus ? 2 : 0
                border.color: Tokens.text
            }
            contentItem: IslandLabel {
                text: connect.text
                font.pixelSize: view.pending ? Tokens.subtitle : Tokens.title
                font.weight: view.pending ? Font.Medium : Font.DemiBold
                color: view.pending ? Tokens.muted : Tokens.accentInk
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                lineHeight: 1
            }
        }
    }
}
