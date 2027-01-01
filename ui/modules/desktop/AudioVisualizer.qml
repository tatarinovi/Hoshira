// Adapted for Hoshira from Nayori/Ryoku. See LICENSES/visualizer.
pragma ComponentBehavior: Bound
import QtQuick
import "vendor"
import "../../design"
import "../../services/audio"

Item {
    id: root
    required property var spec
    property color accent: Tokens.accent
    property color albumAccent: Tokens.accent
    property color albumSecondary: Tokens.secondaryAccent
    property string coverUrl: ""
    property bool preview: false
    property bool fullscreen: false
    readonly property string style: spec.visualizer_style ?? "wave"
    readonly property bool aura: style === "aura"
    readonly property int sceneIndex: ["flame", "fall", "ring", "stars", "city", "rain"].indexOf(style)
    readonly property bool bars: style === "bars"
    readonly property bool live: visible && !preview && !Tokens.userReducedMotion && !AudioHistory.suspended && !guard.stalled
    FrameGuard {
        id: guard
        window: root.Window.window
        enabled: root.fullscreen && root.visible && !root.preview
    }
    property bool subscribed: false
    function subscribe(wanted: bool): void {
        if (wanted === subscribed) return;
        subscribed = wanted;
        AudioHistory.viewers += wanted ? 1 : -1;
    }
    onLiveChanged: subscribe(live)
    Component.onCompleted: subscribe(live)
    Component.onDestruction: subscribe(false)
    // Only catalogue thumbnails use fixed levels. No per-thumbnail timers.
    readonly property var sample: {
        if (!preview) return [];
        const count = aura ? 12 : 24;
        const values = [];
        for (let i=0;i<count;i++)
            values.push(0.5+0.28*Math.sin(i*0.68)+0.15*Math.sin(i*1.7));
        return values;
    }
    readonly property VizItem cfg: VizItem {
        data: ({
            style:root.style, x:0, y:0, w:1, h:1,
            gain:(root.spec.gain ?? 100)/100,
            smoothing:(root.spec.smoothing ?? 50)/100,
            angle:root.spec.angle ?? 0,
            idleWave:root.spec.idle_wave ?? true,
            auraDepth:root.preview ? 15 : 180,
            reflection:0
        })
    }
    readonly property var ramp: {
        const colors = [];
        for (let i = 0; i < 8; ++i) {
            switch (spec.spectrum_color) {
            case "mono": colors.push(accent); break;
            case "cover": colors.push(Qt.tint(albumAccent, Qt.alpha(albumSecondary, i/7))); break;
            case "theme": colors.push(Qt.tint(Tokens.accent, Qt.alpha(Tokens.secondaryAccent, i/7))); break;
            case "hue": colors.push(Qt.hsva((Math.max(0, accent.hsvHue) + i/8) % 1, 0.68, 0.98, 1)); break;
            default: colors.push(spec.gradient ? Qt.tint(accent, Qt.alpha(Tokens.secondaryAccent,i/7))
                                               : Qt.lighter(accent,0.84+i*0.05));
            }
        }
        return colors;
    }
    AuraMotion {
        id: auraMotion
        onBandsChanged: if (active && root.fullscreen) guard.expectFrame()
        cfg: root.cfg
        // Inactive bindings still receive every FFT frame, even with the timer stopped.
        sourceAudio: active ? AudioHistory : null
        frameRate: 30
        adaptive: true
        reduceMotion: Tokens.userReducedMotion
        active: root.live && root.aura
    }
    Motion {
        id: motion
        onLevelsChanged: if (active && root.fullscreen) guard.expectFrame()
        cfg: root.cfg
        sourceAudio: active ? AudioHistory : null
        frameRate: 30
        adaptive: true
        reduceMotion: Tokens.userReducedMotion
        style: root.style
        active: root.live && !root.aura
    }
    Loader {
        anchors.fill: parent
        active: root.sceneIndex >= 0 && root.visible
        sourceComponent: SceneSpectrum {
            mode: root.sceneIndex
            levels: root.preview ? root.sample : motion.levels
            ramp: root.ramp
            coverUrl: root.coverUrl
            preview: root.preview
            activity: root.preview ? 1 : motion.activity
            opacity: root.preview ? 1 : motion.fade
            rotation: root.cfg.angle
        }
    }
    SpectrumField {
        id: field
        anchors.fill: parent
        visible: !root.aura && root.sceneIndex < 0

        levels: !visible ? [] : root.preview ? root.sample : motion.levels
        peaks: !visible ? [] : root.preview ? root.sample : motion.peaks
        energy: !visible ? 0 : root.preview ? 1 : motion.energy
        fade: !visible ? 0 : root.preview ? 1 : motion.fade
        ramp: root.ramp

        style: root.style
        shape: root.cfg.shape
        thickness: root.cfg.thickness
        reflection: root.cfg.reflection
        segments: root.cfg.segments
        // cfg owns the rule, so the bar dims the switch this binding ignores.
        peakCaps: root.cfg.peaks && root.cfg.peaksApply
        glow: root.cfg.bloom
        boxX: 0
        boxY: 0
        boxW: root.cfg.w
        boxH: root.cfg.h
        grow: root.cfg.grow
        angle: root.cfg.angle
        tiltX: root.cfg.tiltX
        tiltY: root.cfg.tiltY
        spin: motion.spinDeg
    }

    AuraField {
        id: auraField
        anchors.fill: parent
        visible: root.aura

        bands: root.preview ? root.sample : auraMotion.bands
        peaks: root.preview ? root.sample : auraMotion.peaks
        energy: root.preview ? 1 : auraMotion.energy
        pulse: auraMotion.pulse
        onset: auraMotion.onset
        phase: auraMotion.phase

        edges: root.cfg.auraEdges
        depth: root.cfg.auraDepth
        span: root.cfg.auraSpan
        taper: root.cfg.auraTaper
        cornerRadius: root.cfg.auraCornerRadius
        join: root.cfg.auraJoin
        cornerBlend: root.cfg.auraCornerBlend
        flow: root.cfg.auraFlow
        material: root.cfg.auraMaterial
        shape: root.cfg.auraShape
        effect: root.cfg.auraEffect
        effectStrength: root.cfg.auraEffectStrength
        colorMode: root.cfg.auraColorMode
        colorSpeed: root.cfg.auraColorSpeed
        bodyOpacity: root.cfg.auraBodyOpacity
        crestStrength: root.cfg.auraCrestStrength
        glow: root.cfg.auraGlow
        glowSpread: root.cfg.auraGlowSpread
        audioRange: root.cfg.auraAudioRange
        thickness: root.cfg.auraThickness
        detail: root.cfg.auraDetail
        bassDrive: root.cfg.auraBassDrive
        trebleDrive: root.cfg.auraTrebleDrive
        transientStrength: root.cfg.auraTransient
        beatGlow: root.cfg.auraBeatGlow
        compression: root.cfg.auraCompression
        sensitivity: root.cfg.auraSensitivity
        idleMotion: root.cfg.auraIdleMotion
        pulseStrength: 0.9
        primaryColor: root.spec.spectrum_color ? root.ramp[0] : root.accent
        secondaryColor: root.spec.spectrum_color ? root.ramp[4] : root.spec.gradient ? Tokens.secondaryAccent : Qt.lighter(root.accent,1.25)
        tertiaryColor: root.spec.spectrum_color ? root.ramp[7] : Tokens.text
        opacity: root.cfg.auraOpacity
    }
}
