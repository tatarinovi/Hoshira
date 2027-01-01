// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import "../../design"
import ".."
import "TimedLines.js" as Timed
import "../audio"
import "../audio/Streams.js" as Streams

// Shared by all outputs. Track selection follows Nayori MusicService.
Scope {
    id: root
    IpcHandler {
        target: "media"
        function yandexPlaying(): bool {
            return root.yandex.selected && root.playing;
        }
        function toggle(): void {
            if (root.player?.canTogglePlaying)
                root.player.togglePlaying();
        }
        function next(): void {
            if (root.player?.canGoNext)
                root.player.next();
        }
        function previous(): void {
            if (root.player?.canGoPrevious)
                root.player.previous();
        }
    }
    required property bool active
    property bool motionActive: active
    property var coreLink: null
    readonly property bool pauseVisualizers: !!coreLink?.gamePauseVisualizers
    readonly property var playerModel: Mpris.players
    readonly property var players: playerModel.values.filter(p => !!p.trackTitle)
    property var pinned: null
    readonly property var activeExternal: players.find(p => p.isPlaying) ?? null
    // Keep pause/resume controls for the same short interval as the island.
    property var recentExternal: null
    onActiveExternalChanged: {
        if (activeExternal) {
            recentHold.stop();
            recentExternal = activeExternal;
        } else if (recentExternal) {
            recentHold.restart();
        }
    }
    Timer { id: recentHold; interval: pauseHold.interval; onTriggered: root.recentExternal = null }
    readonly property var external: pinned === yandex.player ? null
        : pinned && players.includes(pinned) ? pinned
        : activeExternal ?? (recentHold.running && players.includes(recentExternal) ? recentExternal : null)
    readonly property YandexMusic yandex: YandexMusic {
        selected: !root.external
        Component.onCompleted: Qt.callLater(refresh)
    }
    // Desktop scenes share the island's timed lines, even in Line mode.
    property int sceneViewers: 0
    readonly property bool captionsEnabled: sceneViewers > 0
        || (active && coreLink?.panelMode !== "line" && !Tokens.prefs.island?.hidden?.includes("track"))
    readonly property YandexLyrics captions: YandexLyrics {
        service: root.yandex
        enabled: root.captionsEnabled
        allowExternal: !!root.coreLink?.preferences?.lyrics_lrclib
    }
    readonly property var player: external ?? yandex.player
    readonly property bool playing: !!player?.isPlaying
    readonly property bool controlsVisible: playing || (pauseHold.running && !!player)
    // The dashboard is unloaded when the island closes. Count the pause once for all outputs.
    readonly property bool dashboardIdle: (Tokens.prefs.island?.compact_player ?? true) && !playing && !dashboardHold.running
    Timer { id: dashboardHold; interval: (Tokens.prefs.island?.pause_seconds ?? 30) * 1000 }
    readonly property real position: player?.positionSupported ? player.position : 0
    readonly property var timedLines: !captionsEnabled || !controlsVisible || !player?.positionSupported ? []
        : yandex.selected ? captions.lines : Timed.fromMpris(player.metadata)
    property int lineIndex: -1
    readonly property string currentLine: timedLines.length
        ? (timedLines[lineIndex]?.text || "").replace(/\s+/g," ").trim() || "♪" : ""
    readonly property real playbackRate: yandex.selected ? 1 : (player?.rate ?? 1)
    // CompactLine subscribes until its last fade-out frame. All screens share one clock.
    property int captionViewers: 0
    readonly property string lineMode: captionViewers && !Tokens.reducedMotion ? "animated"
        : captionViewers || sceneViewers ? "static" : "hidden"
    property real lineProgress: 0
    property real nextStamp: -1
    property double sampledAt: Date.now()
    function alignLine(seconds: real): void {
        sweep.stop();
        boundary.stop();
        if (!timedLines.length) {
            lineIndex = -1;
            lineProgress = 0;
            return;
        }
        const stamp = Timed.compactTiming(timedLines,seconds,player?.length ?? 0);
        lineIndex = stamp.index;
        nextStamp = stamp.next ?? -1;
        if (!playing || lineMode === "hidden") return;
        if (lineMode === "animated") lineProgress = stamp.fraction;
        if (playbackRate <= 0 || stamp.remaining <= 0) return;
        const delay = Math.max(1, Math.ceil(stamp.remaining * 1000 / playbackRate));
        if (lineMode === "animated" && lineIndex >= 0) {
            sweep.duration = delay;
            sweep.start();
        } else if (nextStamp >= 0) {
            // For static captions and the leading music note, only the next line matters.
            boundary.interval = delay;
            boundary.start();
        }
    }
    onLineModeChanged: {
        if (lineMode === "hidden") {
            sweep.stop();
            boundary.stop();
        } else if (playing) {
            // A player update may be several seconds old when a panel closes.
            const elapsed = Math.max(0, (Date.now() - sampledAt) / 1000);
            alignLine(position + elapsed * playbackRate);
        }
    }
    onTimedLinesChanged: alignLine(position)
    onPositionChanged: {
        sampledAt = Date.now();
        if (lineMode !== "hidden" && timedLines.length) alignLine(position);
    }
    onPlaybackRateChanged: if (timedLines.length) alignLine(position)
    Timer {
        id: boundary
        onTriggered: if (root.nextStamp >= 0) root.alignLine(root.nextStamp - 0.5)
    }
    NumberAnimation {
        id: sweep
        target: root
        property: "lineProgress"
        to: 1
        onFinished: if (root.nextStamp >= 0) root.alignLine(root.nextStamp - 0.5)
    }
    onPlayerChanged: pauseHold.stop()
    onPlayingChanged: {
        if (playing) {
            sampledAt = Date.now();
            dashboardHold.stop();
            pauseHold.stop();
            alignLine(position);
        } else {
            dashboardHold.restart();
            sweep.stop();
            boundary.stop();
            if (player?.trackTitle) pauseHold.restart();
        }
    }
    Timer {
        id: pauseHold
        interval: 10000
    }
    Timer {
        running: (root.active || root.sceneViewers > 0) && !root.yandex.selected && root.playing && !!root.player?.positionSupported
        repeat: true
        interval: 500
        onTriggered: root.player.positionChanged()
    }

    readonly property var microphone: Pipewire.defaultAudioSource
    readonly property bool inputAvailable: Pipewire.ready && !!microphone?.audio
    readonly property bool inputMuted: inputAvailable && !!microphone?.audio?.muted
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool available: Pipewire.ready && !!sink?.audio
    readonly property bool muted: available && !!sink?.audio?.muted
    readonly property real volume: available ? sink?.audio?.volume ?? 0 : 0
    readonly property bool monitoring: motionActive && playing && available && !Tokens.reducedMotion
    readonly property real energy: monitoring && !muted ? Math.min(1, Math.sqrt(Math.max(0, meter.peak))) : 0
    readonly property real cpu: sampler.load
    signal beat(real strength)
    property real previousEnergy: 0
    onEnergyChanged: {
        if (energy - previousEnergy > 0.15)
            beat(energy);
        previousEnergy = energy;
    }
    CpuSampler {
        id: sampler
        active: root.motionActive && !Tokens.reducedMotion
    }
    PwObjectTracker {
        objects: [root.sink, root.microphone].filter(node => !!node)
    }
    PwNodePeakMonitor {
        id: meter
        node: root.monitoring ? root.sink : null
        enabled: root.monitoring
    }
    readonly property var nodeModel: Pipewire.nodes
    readonly property var audioDevices: nodeModel.values.filter(n => !n.isStream && !!n.audio)
    readonly property var linkModel: Pipewire.linkGroups
    readonly property var audioLinks: linkModel.values.filter(link => link.source?.audio && link.target?.audio
        && (link.source.isStream || link.target.isStream))
    PwObjectTracker {
        objects: root.audioLinks
    }
    PwObjectTracker {
        objects: root.nodeModel.values.filter(node => node.isStream && !!node.audio)
    }
    function lookupApp(id: string): var {
        return DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(id) : null;
    }
    readonly property var captureStreams: Streams.activeStreams(audioLinks, PwLinkState.Active, true)
    readonly property var captureGroups: Streams.groupStreams(captureStreams, lookupApp, () => "")
    readonly property var microphoneUsers: captureGroups.map(group => group.name)
    MicDucking {
        enabled: !!root.coreLink?.micDucking
        captures: root.captureGroups
        playback: root.playbackGroups
    }
    readonly property var playbackGroups: Streams.groupStreams(
        Streams.activeStreams(audioLinks, PwLinkState.Active, false), lookupApp,
        icon => icon ? Quickshell.iconPath(icon, true) : "")

    // Read levels separately so dragging a slider doesn't recreate the delegates.
    function groupVolume(group: var): real {
        return group.nodes.reduce((level, node) => Math.max(level, node?.audio?.volume ?? 0), 0);
    }
    function groupMuted(group: var): bool {
        return group.nodes.every(node => !!node?.audio?.muted);
    }
    function setGroupVolume(group: var, value: real): void {
        for (const node of group.nodes)
            if (node?.ready && node.audio)
                node.audio.volume = Math.max(0, Math.min(1, value));
    }
    function toggleGroupMute(group: var): void {
        const mute = !groupMuted(group);
        for (const node of group.nodes)
            if (node?.ready && node.audio)
                node.audio.muted = mute;
    }
    function selectDevice(node: var): void {
        if (node.isSink)
            Pipewire.preferredDefaultAudioSink = node;
        else
            Pipewire.preferredDefaultAudioSource = node;
    }
    function inputVolume(value: real): void {
        if (inputAvailable)
            microphone.audio.volume = Math.min(1, Math.max(0, value));
    }
    function toggleInput(): void {
        if (inputAvailable)
            microphone.audio.muted = !inputMuted;
    }
    function setVolume(value: real): void {
        if (!available)
            return;
        sink.audio.volume = Math.max(0, Math.min(1, value));
    }
    function scrollVolume(delta: real): void {
        if (available && delta) setVolume(volume + delta / 120 * 0.05);
    }
    function toggleMuted(): void {
        if (!available)
            return;
        sink.audio.muted = !sink.audio.muted;
    }
}
