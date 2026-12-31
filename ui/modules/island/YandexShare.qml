import "../../i18n/Tr.js" as Tr
import QtQuick
import Quickshell

YandexButton {
    required property var track
    // Only share a public catalogue URL, never playback or artwork URLs.
    readonly property string shareUrl: {
        if (!track?.title || track.streamActive || track.loading) return "";
        const album = String(track.albumId ?? "");
        const song = String(track.trackId ?? "");
        if (!/^[1-9][0-9]*$/.test(album) || !/^[1-9][0-9]*$/.test(song)) return "";
        return "https://music.yandex.ru/album/" + album + "/track/" + song;
    }
    visible: !!shareUrl
    symbol: copied.running ? "check" : "share"
    text: copied.running ? Tr.t("yandexShare.link") : Tr.t("yandexShare.copyLinkTrack")
    accent: copied.running
    Timer { id: copied; interval: 1500 }
    onShareUrlChanged: copied.stop()
    onClicked: {
        if (!shareUrl) return;
        Quickshell.clipboardText = shareUrl;
        copied.restart();
    }
}
