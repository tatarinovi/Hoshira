pragma ComponentBehavior: Bound
import QtQuick
import "island/TimedLines.js" as Timed

// The compact line lives outside the player page, once per shell.
QtObject {
    id: root
    required property var service
    required property bool allowExternal
    property bool enabled: true
    readonly property var state: service.snapshot
    readonly property string track: service.selected && service.connected && state.authenticated
        && state.preferences?.showBarLyrics && !state.streamActive ? String(state.trackId || "") : ""
    readonly property var nativeLines: enabled ? Timed.fromYandex(state) : []
    readonly property var lines: nativeLines.length ? nativeLines
        : track && track === owner && (!external || allowExternal) ? result : []
    property string owner: ""
    property var result: []
    property bool external: false
    property int attempts: 0
    property var request: null
    function reset(): void {
        retry.stop();
        cancel();
        owner = track;
        attempts = 0;
        result = [];
        external = false;
        if (enabled && track && !nativeLines.length) retry.restart();
    }
    onEnabledChanged: {
        if (!enabled) {
            retry.stop();
            cancel();
        } else if (!result.length) Qt.callLater(reset);
    }
    onTrackChanged: Qt.callLater(reset)
    onAllowExternalChanged: Qt.callLater(reset)
    onNativeLinesChanged: if (nativeLines.length) {
        retry.stop();
        cancel();
    }
    Component.onCompleted: Qt.callLater(reset)
    Component.onDestruction: cancel()
    property Timer retry: Timer {
        interval: root.attempts ? 1100 : 240
        onTriggered: {
            if (!root.enabled || !root.track || root.track !== root.owner || root.nativeLines.length) return;
            if (root.service.current?.command !== "lyrics" && !root.service.pending.some(item => item.command === "lyrics"))
                root.service.send({command:"lyrics"});
        }
    }
    property Connections listener: Connections {
        target: root.service
        function onReceived(command: string, reply: var): void {
            if (!root.enabled || command !== "lyrics" || !root.track || root.owner !== root.track
                    || String(reply.trackId || "") !== root.track) return;
            root.retry.stop();
            if (reply.loading) {
                if (++root.attempts < 16) root.retry.restart();
                return;
            }
            const rows = Timed.fromYandex({trackId:root.track, lyrics:reply});
            if (rows.length) {
                root.cancel();
                root.external = false;
                root.result = rows;
            } else if (root.allowExternal && !root.nativeLines.length && !root.external) {
                root.external = true;
                root.lookup(false);
            }
        }
    }
    function cancel(): void {
        deadline.stop();
        const active = request;
        request = null;
        if (active) active.abort();
    }
    property Timer deadline: Timer { interval: 6000; onTriggered: root.cancel() }
    function lookup(search: bool): void {
        const title = String(state.title || "").trim();
        const artist = String(state.artist || "").trim();
        const seconds = Number(state.duration);
        if (!track || !allowExternal || !title || !artist || !(seconds > 0) || title.length + artist.length > 500) return;
        const xhr = new XMLHttpRequest();
        request = xhr;
        xhr.onreadystatechange = function() {
            if (root.request !== xhr || xhr.readyState !== XMLHttpRequest.DONE) return;
            root.deadline.stop();
            root.request = null;
            if (root.owner !== root.track || !root.allowExternal || root.nativeLines.length) return;
            if (xhr.status === 200 && xhr.responseText.length <= 1024000) {
                try {
                    const data = JSON.parse(xhr.responseText);
                    root.result = Timed.matchLrc(search ? data : [data], title, artist, seconds);
                } catch (_) { return; }
            }
            if (!search && !root.result.length && [200,404].includes(xhr.status)) root.lookup(true);
        };
        xhr.open("GET", "https://lrclib.net/api/" + (search ? "search" : "get")
            + "?track_name=" + encodeURIComponent(title) + "&artist_name=" + encodeURIComponent(artist)
            + (search ? "" : "&duration=" + Math.round(seconds)));
        deadline.restart();
        xhr.send();
    }
}
