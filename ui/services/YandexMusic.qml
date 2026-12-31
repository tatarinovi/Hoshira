pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// One request per local connection. The optional service owns playback and credentials.
Scope {
    id: service
    property bool selected: false
    property bool viewOpen: false
    property var snapshot: ({})
    readonly property string sourceLabel: {
        if (!snapshot.title) return "";
        if (snapshot.streamActive) return Tr.t("yandexMusic.generatedStream");
        const kind = snapshot.queueSourceKind || "";
        if (snapshot.waveActive || kind === "wave") return Tr.t("common.myWave");
        if (kind === "likes") return Tr.t("common.liked");
        const name = String(snapshot.queueSourceName || snapshot.queueName || "").trim();
        const category = ({playlist:Tr.t("common.playlist"),catalog_playlist:Tr.t("common.playlist"),artist:Tr.t("common.artist"),
            album:Tr.t("common.album"),search:Tr.t("common.search"),station:Tr.t("yandexMusic.station")})[kind] || "";
        if (!name || !category || name.toLowerCase().startsWith(category.toLowerCase())) return name || category;
        return category + " · " + name;
    }
    property string error: ""
    property bool actionError: false
    // Hoshira and Music Server can start in either order at login.
    property int retries: 5
    property string startError: ""
    function startServer(): void {
        if (loading || connected) return;
        reconnect.stop();
        startError = "";
        starter.running = true;
    }
    Process {
        id: starter
        command: ["systemctl", "--user", "start", "yandex-music.service"]
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0) {
                service.startError = Tr.t("yandexMusic.failedStartCheckMusicServer");
                return;
            }
            service.retries = 5;
            service.refresh();
        }
    }
    property bool connected: false
    property var pending: []
    property var current: null
    property int transitionReads: 0
    readonly property bool loading: starter.running || !!current && (!connected || !["details","status"].includes(current.command))
    signal received(string command, var reply)

    readonly property QtObject player: QtObject {
        readonly property string identity: Tr.t("common.yandexMusic")
        readonly property string trackTitle: service.snapshot.title || ""
        readonly property string trackArtist: service.snapshot.artist || ""
        readonly property string trackAlbum: service.snapshot.album || ""
        readonly property string trackArtUrl: service.snapshot.artUrl || ""
        readonly property bool isPlaying: service.connected && !!service.snapshot.playing
        readonly property real length: Number(service.snapshot.duration) || 0
        readonly property bool lengthSupported: length > 0
        readonly property bool positionSupported: lengthSupported
        readonly property real position: Number(service.snapshot.position) || 0
        readonly property bool canTogglePlaying: service.connected && !!trackTitle
        readonly property bool canGoNext: canTogglePlaying
        readonly property bool canGoPrevious: canTogglePlaying
        function togglePlaying(): void { service.send({command:"pause"}); }
        function next(): void { service.send({command:"next"}); }
        function previous(): void { service.send({command:"previous"}); }
    }

    onSelectedChanged: {
        if (!selected) {
            pending = [];
            transition.stop();
            transitionReads = 0;
        }
        else Qt.callLater(refresh);
    }
    onViewOpenChanged: if (viewOpen) refresh()
    function refresh(): void {
        if (!selected && !viewOpen) return;
        reconnect.stop();
        const name = viewOpen ? "details" : "status";
        if (current?.command !== name && !pending.some(item => item.command === name))
            send({command:name});
    }
    function send(request: var): void {
        if (!request?.command || pending.length >= 16) return;
        pending = pending.concat([request]);
        pump();
    }
    function pump(): void {
        if (current || !pending.length || channel.connected) return;
        current = pending[0];
        pending = pending.slice(1);
        timeout.restart();
        channel.connected = true;
    }
    function deferFailure(): void {
        // Do not close the socket inside Quickshell's native error handler.
        const request = current;
        Qt.callLater(() => { if (service.current === request) service.failed(); });
    }
    function failed(): void {
        if (!current) return;
        timeout.stop();
        pending = [];
        current = null;
        connected = false;
        transition.stop();
        transitionReads = 0;
        snapshot = {};
        actionError = false;
        error = Tr.t("yandexMusic.noConnectionMusic");
        if ((selected || viewOpen) && retries > 0) {
            reconnect.interval = 1000 * (1 << (5 - retries));
            --retries;
            reconnect.restart();
        }
        channel.connected = false;
    }
    function finish(data: string): void {
        if (!current) return;
        let reply;
        try { reply = JSON.parse(data); } catch (_) { failed(); return; }
        if (!reply || typeof reply !== "object" || Array.isArray(reply)) { failed(); return; }
        const name = current.command;
        const read = name === "status" || name === "details";
        timeout.stop();
        current = null;
        channel.connected = false;
        connected = true;
        startError = "";
        reconnect.stop();
        retries = 5;
        if (!read || reply.error || !actionError || !reply.authenticated) {
            actionError = !read && !!reply.error;
            error = reply.error || "";
            if (actionError) dismiss.restart();
        }
        // A stopped stream can still return a complete, authenticated snapshot.
        if (read && typeof reply.authenticated === "boolean") {
            for (const key of ["queueTracks","libraryTracks","playlists"]) {
                if (!reply[key] || !snapshot[key] || reply[key].length !== snapshot[key].length) continue;
                if (key === "queueTracks" && Number.isInteger(reply.queueRevision)) {
                    // The server also marks the currently playing row independently of the revision.
                    if (reply.queueRevision === snapshot.queueRevision && reply.queueIndex === snapshot.queueIndex)
                        reply[key] = snapshot[key];
                } else if (JSON.stringify(reply[key]) === JSON.stringify(snapshot[key])) {
                    reply[key] = snapshot[key];
                }
            }
            // Reuse unchanged catalogue rows while position updates arrive.
            if (reply.catalog && snapshot.catalog && Number.isInteger(reply.catalogRevision)
                    && reply.catalogRevision === snapshot.catalogRevision)
                reply.catalog = snapshot.catalog;
            if (reply.features?.identity && Number.isInteger(reply.features.revision)
                    && reply.features.identity === snapshot.features?.identity
                    && reply.features.revision === snapshot.features.revision)
                reply.features = snapshot.features;
            // Suppress identical paused snapshots, preserving action callbacks below.
            if (Object.keys(reply).length !== Object.keys(snapshot).length
                    || Object.keys(reply).some(key => reply[key] !== snapshot[key]))
                snapshot = reply;
            // A manual selection can launch mpv after our first status reply.
            if (reply.loadingKind === "track" && reply.loading && transitionReads < 3) {
                if (!transition.running) transition.start();
            } else if (!reply.loading) {
                transitionReads = 0;
            }
        }
        received(name,reply);
        Qt.callLater(pump);
        if (!read) Qt.callLater(refresh);
    }
    Timer { id: reconnect; onTriggered: service.refresh() }
    Timer {
        id: dismiss
        interval: 6000
        onTriggered: if (service.actionError) {
            service.error = "";
            service.actionError = false;
        }
    }
    Timer { id: timeout; interval: 15000; onTriggered: service.failed() }
    // mpv and the server receive file-loaded independently. Give the server
    // a moment to commit its new metadata, and queue behind any old read.
    Timer {
        id: transition
        interval: service.transitionReads === 0 ? 50 : service.transitionReads * 120
        onTriggered: {
            if (!service.selected && !service.viewOpen) return;
            ++service.transitionReads;
            const name = service.viewOpen ? "details" : "status";
            if (!service.pending.some(item => item.command === name))
                service.send({command: name});
        }
    }
    Socket {
        id: playbackEvents
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hoshira-yandex-music/omarchy-yandex-music-mpv.sock"
        // Read events only. Metadata and playback commands still go through Music Server.
        readonly property bool listen: service.connected && (service.selected || service.viewOpen)
            && !!service.snapshot.playing && !!service.snapshot.authenticated
        onListenChanged: connected = listen
        parser: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                let event;
                try { event = JSON.parse(data); } catch (_) { return; }
                if (event?.event === "file-loaded" || event?.event === "seek") {
                    service.transitionReads = 0;
                    transition.restart();
                }
            }
        }
    }
    Timer {
        running: service.connected && (service.viewOpen || service.selected)
        // When mpv supplies track transitions, the timer only corrects drift.
        interval: service.viewOpen ? 1100 : !service.snapshot.playing ? 6000
            : playbackEvents.connected ? 4000 : 2000
        repeat: true
        onTriggered: service.refresh()
    }
    Socket {
        id: channel
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hoshira-yandex-music/omarchy-yandex-music.sock"
        onError: service.deferFailure()
        onConnectionStateChanged: {
            if (connected && service.current) {
                write(JSON.stringify(service.current) + "\n");
                flush();
            } else if (!connected && service.current) service.deferFailure();
        }
        parser: SplitParser {
            splitMarker: "\n"
            onRead: data => service.finish(data)
        }
    }
}
