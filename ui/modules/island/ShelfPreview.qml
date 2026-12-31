pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import Quickshell.Io
import "../../design"

Item {
    id: preview
    objectName: "shelfPreview"
    required property string executable
    required property string uri
    property int generation: 0
    property var result: null
    readonly property bool media: result?.kind === "video" || result?.kind === "image"
    function refresh(): void {
        generation++;
        result = null;
        debounce.restart();
    }
    onUriChanged: refresh()
    onExecutableChanged: refresh()

    // A single outstanding job. During rapid navigation only request the
    // last file, and discard replies from all previous selections.
    Timer {
        id: debounce
        interval: 75
        onTriggered: {
            if (reader.running || !preview.uri) return;
            if (!preview.executable || !preview.uri.startsWith("file:///")) {
                preview.result = {message:Tr.t("shelfPreview.previewUnavailable")};
                return;
            }
            reader.ticket = preview.generation;
            reader.command = ["timeout", "-k", "1", "10", preview.executable,
                "shelf", "preview", decodeURIComponent(preview.uri.slice(7))];
            reader.running = true;
        }
    }
    Process {
        id: reader
        property int ticket: 0
        stdout: StdioCollector { id: output }
        onExited: {
            if (ticket !== preview.generation) {
                debounce.restart();
                return;
            }
            let reply;
            try { reply = JSON.parse(output.text); } catch (_) {}
            if (reply?.ok && (reply.kind === "text" && typeof reply.text === "string"
                || ["image","video"].includes(reply.kind) && reply.source?.startsWith("data:image/jpeg;base64,"))) {
                preview.result = reply;
            } else {
                preview.result = {message: reply?.error?.message || Tr.t("shelfPreview.failedLoadFile")};
            }
        }
    }
    Image {
        id: picture
        objectName: "shelfPicture"
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: false
        source: preview.media ? preview.result.source : ""
    }
    Flickable {
        id: scroll
        visible: preview.result?.kind === "text"
        anchors.fill: parent
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        onVisibleChanged: contentY = 0
        Text {
            id: body
            objectName: "shelfText"
            width: scroll.width
            text: scroll.visible ? preview.result?.text ?? "" : ""
            textFormat: Text.PlainText
            color: Tokens.text
            font.family: Tokens.monoFont
            font.pixelSize: Tokens.body
            wrapMode: Text.Wrap
        }
    }
    IslandLabel {
        anchors.centerIn: parent
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        color: Tokens.muted
        text: !preview.result ? Tr.t("common.loading") : preview.result.message
            || (picture.status === Image.Error ? Tr.t("shelfPreview.failedShow")
                : preview.result.kind === "text" && !preview.result.text ? Tr.t("shelfPreview.file") : "")
    }
}
