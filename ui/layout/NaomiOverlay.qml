pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../modules/naomi"
import "../services"
import "../design"

PanelWindow { // qmllint disable uncreatable-type
    id: surface
    required property var preferences
    property CoreLink link: null
    property NaomiChat chat: null
    property var panels: []
    NaomiTargets {
        id: targets
        source: perch
        panels: surface.panels
        paused: !surface.threeD || !surface.shown
    }
    NaomiTrip {
        id: trip
        objectName: "naomi-trip"
        space: targets.snapshot
        size: surface.figureHeight
        home: carry.homeX + surface.figureWidth / 2
        onLeft: carry.dockLeft
        enabled3D: surface.threeD && surface.entered && surface.animate
        headphones: !!surface.preferences.naomi_3d?.headphones
        readonly property bool addressed: surface.touching || surface.petting || !!surface.chat?.view
            || (surface.chat?.reaction ?? "Idle") !== "Idle"
        onAddressedChanged: if (addressed) interrupt(false)
        engaged: carry.pressed || carry.busy || surface.musicPlaying || addressed
    }
    readonly property rect figure: trip.active && !carry.dragging && !carry.returning
        ? Qt.rect(Math.round(trip.center - figureWidth/2), Math.round(carry.homeY - trip.lift), figureWidth, figureHeight)
        : Qt.rect(carry.figureX, carry.figureY, figureWidth, figureHeight)
    // В холсте есть прозрачный запас под поднятые руки. Для диалога
    // используем габариты головы в нейтральной позе обоих рендеров.
    readonly property rect headBounds: {
        const ears = threeD ? preferences.naomi_3d?.ears : (preferences.naomi_ears ?? true);
        const crown = threeD ? (ears ? .08 : .115) : (ears ? .02 : .045);
        const radius = figure.height * (threeD ? .08 : .085);
        const center = figure.x + figure.width / 2 + (lean?.headX ?? 0) * figure.height / 1044;
        return Qt.rect(center + trip.headX - radius, figure.y + trip.headY + crown * figure.height, 2 * radius, 2 * radius);
    }
    readonly property real until: preferences.naomi_hidden_until ?? 0
    property real now: Date.now() / 1000
    readonly property bool hidden: until < 0 || until > now
    function refreshDeadline(): void {
        now = Date.now() / 1000;
        if (until > 0 && until <= now && chat?.available) chat.restore();
    }
    onUntilChanged: refreshDeadline()
    Timer {
        // Absolute time, including sleep. The minute clock also catches resume.
        running: surface.until > surface.now
        interval: Math.min(2147483647, Math.max(1, Math.ceil(1000 * (surface.until - surface.now))))
        onTriggered: surface.refreshDeadline()
    }
    SystemClock {
        enabled: surface.until > surface.now
        precision: SystemClock.Minutes
        onDateChanged: Qt.callLater(surface.refreshDeadline)
    }
    property bool quiet: true
    readonly property bool stroking: threeD ? petting : (actor?.stroke.energy ?? 0) > 0
    property var previousLook: null
    onPreferencesChanged: Qt.callLater(checkLook)
    function checkLook(): void {
        const p = preferences;
        const model = p.naomi_3d;
        const look = model?.enabled
            ? {mode: 3, outfit: model.outfit, accessories: [model.ears, model.headphones, model.clips, model.ornaments].join("/")}
            : {mode: 2, outfit: [p.naomi_base, p.naomi_outfit, p.naomi_upper].join("/"),
                accessories: [p.naomi_ears, p.naomi_headphones].join("/")};
        const before = previousLook;
        previousLook = p.naomi_enabled ? look : null;
        if (!previousLook || before?.mode !== look.mode) return;
        if (look.outfit !== before.outfit) chat?.aside.offer("outfit.changed");
        else if (look.accessories !== before.accessories) chat?.aside.offer("accessory.changed");
    }
    Timer { id: strokeEnd; interval: 350 }
    onStrokingChanged: {
        if (!stroking) strokeEnd.restart();
        else if (!strokeEnd.running && !carry.pressed && !carry.busy) chat?.aside.offer("head.stroked");
    }
    SystemClock {
        enabled: surface.shown && !!surface.chat?.persona.enabled
        precision: SystemClock.Minutes
        property string lastPeriod: ""
        onEnabledChanged: lastPeriod = ""
        onDateChanged: {
            if (!enabled || !surface.chat) return;
            const period = surface.chat.aside.period(date.getHours());
            if (lastPeriod && lastPeriod !== period) surface.chat.aside.offer("time." + period);
            lastPeriod = period;
        }
    }
    // Одна возможность после спокойной паузы рядом с Наоми, без опроса.
    Timer {
        property real nextChance: 0
        interval: 3500
        running: !!surface.chat?.aside.allowed && !surface.stroking && !carry.busy && !carry.pressed
            && (surface.threeD ? strokes.tracking && strokes.onHead : !!surface.actor?.cursorHere)
        onTriggered: {
            if (Date.now() < nextChance) return;
            nextChance = Date.now() + 3600000;
            surface.chat?.aside.offer("aside.ready");
        }
    }
    Binding {
        target: surface.chat?.aside ?? null
        property: "initiativeAllowed"
        when: !!surface.chat
        value: !carry.busy && !carry.pressed && !surface.stroking
    }
    Binding {
        target: surface.chat?.aside ?? null
        property: "allowed"
        when: !!surface.chat
        value: surface.shown && !surface.quiet && !perch.fullscreen
            && !!surface.chat?.persona.enabled && !surface.chat.quickBlocked && !surface.chat.view && !surface.chat.busy
    }
    property bool musicPlaying: false
    property bool paused: false
    property bool animate: true
    readonly property bool requested: !!preferences.naomi_enabled
    readonly property string selected: preferences.naomi_output ?? ""
    property string initialOutput: ""
    readonly property string pinned: selected || initialOutput
    readonly property var output: Quickshell.screens.find(s => s.name === pinned) ?? null
    // Не переносим Wayland-поверхность с неявным захватом до отпускания.
    // Координаты QScreen и MouseArea уже в логических единицах.
    property string destination: ""
    readonly property var travel: destination ? Quickshell.screens.find(s => s.name === destination) ?? null : null
    readonly property bool travelBlocked: !!travel && !!link?.conceals("naomi", travel.name)
    readonly property var visual: travelBlocked ? output : travel ?? output
    onTravelBlockedChanged: if (travelBlocked) Qt.callLater(cancelMissingOutput)
    readonly property int sw: visual?.width ?? 0
    readonly property int sh: visual?.height ?? 0
    function route(position: point): void {
        if (!output) return;
        const x = output.x + position.x, y = output.y + position.y;
        const next = Quickshell.screens.find(s => x >= s.x && x < s.x + s.width
            && y >= s.y && y < s.y + s.height);
        destination = next && next !== output && !link?.conceals("naomi", next.name) ? next.name : "";
    }
    onTravelChanged: if (destination && !travel) Qt.callLater(cancelMissingOutput)
    function cancelMissingOutput(): void {
        if (destination && (!travel || travelBlocked)) {
            confirmation.stop();
            carry.reset();
        }
    }
    Timer {
        id: confirmation
        interval: 2000
        onTriggered: surface.destination = ""
    }
    readonly property ModularFigure actor: scene.item as ModularFigure
    property bool desktopReady: true
    readonly property bool wants3D: preferences.naomi_3d?.enabled === true
    readonly property bool threeD: wants3D && renderer.ready
    readonly property bool prepared: shown && desktopReady && (wants3D ? threeD : !!actor?.ready)
    property real reveal: 0
    onPreparedChanged: {
        entrance.stop();
        if (prepared && animate) entrance.start();
        else reveal = prepared ? 1 : 0;
    }
    onAnimateChanged: {
        if (!animate) cancelTouch();
        if (!animate && entrance.running) entrance.complete();
    }
    NumberAnimation {
        id: entrance
        target: surface
        property: "reveal"
        from: 0; to: 1
        duration: 420
        easing.type: Easing.OutCubic
    }
    readonly property bool entered: prepared && reveal === 1
    // Касание не накапливает энергию поглаживания и не запускает его реплику.
    property real touch: 0
    readonly property bool touching: tap.running
    SequentialAnimation {
        id: tap
        NumberAnimation { target: surface; property: "touch"; to: 1; duration: 135; easing.type: Easing.OutQuad }
        NumberAnimation { target: surface; property: "touch"; to: 0; duration: 620; easing.type: Easing.InOutSine }
    }
    function cancelTouch(): void {
        tap.stop();
        touch = 0;
    }
    onEnteredChanged: if (!entered) cancelTouch()
    readonly property bool petting: threeD && animate && !carry.busy && !carry.pressed && petHold.running
    readonly property bool interactive: entered && (threeD || !actor?.software)
    readonly property EdgeLean lean: actor?.lean ?? null
    function pin(): void {
        if (!requested || selected) initialOutput = "";
        else if (!initialOutput && perch.outputName) initialOutput = perch.outputName;
    }
    onSelectedChanged: Qt.callLater(pin)
    onRequestedChanged: Qt.callLater(pin)
    NaomiPerch {
        id: perch
        link: surface.link
        enabled: surface.requested
        pinned: surface.visual?.name ?? surface.pinned
        onOutputNameChanged: surface.pin()
    }
    Timer {
        // Pin the first display only once if the compositor has no focus data.
        running: surface.requested && !surface.pinned && Quickshell.screens.length > 0
        interval: 500
        onTriggered: surface.initialOutput = Quickshell.screens[0].name
    }
    screen: output
    visible: shown
    readonly property bool shown: requested && !hidden && !!output && !paused && !perch.overview
        && !(perch.fullscreen && (preferences.naomi_hide_fullscreen ?? true))
    color: "transparent"
    anchors { top: true; left: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "hoshira-naomi"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    readonly property bool expanded: (perch.umbriel || carry.multiOutput) && !threeD && (carry.dragging || carry.returning)
    implicitHeight: expanded && output ? output.height : figureHeight
    readonly property int figureHeight: Math.max(1, Math.round(Math.min(sh * 0.8, sw * 0.9,
        (preferences.naomi_fit_area ? (sh - 2 * (Tokens.islandHeight + 2 * Tokens.gap)) / 2
            : Math.max(246, Math.min(sh * 0.29, 440))) * (preferences.naomi_scale ?? 100) / 100)))
    // На Umbriel перемещаем 2.5D внутри одного слоя до конца возврата.
    readonly property int figureWidth: Math.ceil(figureHeight * (wants3D ? 680 : 420) / 1044)
    readonly property int padding: wants3D ? 0 : Math.ceil(figureHeight * 130 / 1044)
    readonly property int seatMargin: trip.dock ? Math.ceil(figureHeight * .25) : 0
    implicitWidth: expanded && output ? output.width : figureWidth + 2 * (padding + seatMargin)
    // qmllint disable missing-property
    margins.left: carry.windowX
    margins.top: carry.windowY
    // qmllint enable missing-property
    onOutputChanged: {
        if (confirmation.running && output?.name === destination) {
            confirmation.stop();
            destination = "";
        } else {
            confirmation.stop();
            carry.reset();
        }
    }

    // Only pressable areas inside the silhouette. A moving return flight
    // must not intercept clicks in the windows it crosses.
    component Hit: Region {
        required property rect box
        readonly property real scale: surface.figureHeight / 1044
        // Сужаем область ввода вместе с силуэтом. Вне поворота сохраняем
        // исходные прямоугольники, в том числе при переносе.
        required property real profileWidth
        property real shift: 0
        readonly property real yaw: surface.lean?.turn ?? 0
        readonly property real span: box.width + (profileWidth - box.width) * yaw
        readonly property real center: (box.x + .5 * box.width) * (1 - yaw) + 210 * yaw + shift
        x: Math.round(scene.x + (center + (surface.threeD ? 130 : 0) - span / 2) * scale)
        y: Math.round(scene.y + box.y * scale)
        width: carry.enabled && !carry.returning && !surface.travel
            && box.y * scale < surface.figureHeight - trip.cut ? Math.round(span * scale) : 0
        height: Math.round(box.height * scale)
        radius: Math.round(Math.min(width, height) * .35)
    }
    mask: trip.sit >= .35 ? seatedMask : uprightMask
    readonly property Region seatedMask: Region {
        Region {
            x: Math.round(scene.x + surface.figureWidth/2 + trip.headX - .08 * surface.figureHeight)
            y: Math.round(.11 * surface.figureHeight + trip.headY)
            width: Math.round(.16 * surface.figureHeight)
            height: width
            radius: width/2
        }
        Region {
            x: Math.round(scene.x + surface.figureWidth/2 - .32*surface.figureHeight)
            y: Math.round(surface.figureHeight * (.72 + .08 * trip.ease((trip.frame - 255)/60)))
            width: Math.round(.68 * surface.figureHeight)
            height: Math.round(.15*surface.figureHeight)
        }
    }
    readonly property Region uprightMask: Region {
        Hit {
            profileWidth: 108
            shift: surface.lean?.headX ?? 0
            readonly property var stroke: surface.actor?.stroke
            box: surface.threeD ? Qt.rect(122, 116, 176, 166)
                : Qt.rect(150 + (stroke?.tilt ?? 0) * 87 + (stroke?.reach ?? 0) * 12, 58, 120, 120)
        }
        Hit { box: Qt.rect(192, 165, 36, 87); profileWidth: 30; shift: surface.lean?.headX ?? 0 }
        Hit { box: Qt.rect(120, 230, 180, 79); profileWidth: 89; shift: surface.lean?.ribX ?? 0 }
        Hit { box: Qt.rect(166, 287, 88, 155); profileWidth: 72; shift: surface.lean?.waistX ?? 0 }
        Hit { box: Qt.rect(133, 428, 154, 98); profileWidth: 100; shift: surface.lean?.hipX ?? 0 }
        Hit { box: Qt.rect(140, 502, 51, 206); profileWidth: 48; shift: surface.lean?.hipX ?? 0 }
        Hit { box: Qt.rect(228, 502, 51, 206); profileWidth: 48; shift: surface.lean?.hipX ?? 0 }
        Hit { box: Qt.rect(143, 696, 25, 329); profileWidth: 28; shift: surface.lean?.legX ?? 0 }
        Hit { box: Qt.rect(251, 696, 25, 329); profileWidth: 28; shift: surface.lean?.legX ?? 0 }
    }

    NaomiListening {
        id: music
        active: surface.visible && !!surface.preferences.naomi_headphones
        playing: surface.musicPlaying
    }
    NaomiPointer {
        id: pointer
        outputName: surface.output?.name ?? ""
        active: surface.visible && surface.animate && surface.interactive
    }
    HeadStroke {
        id: strokes
        // В Dock.Rest грудь постепенно оказывается сбоку от головы.
        // Локальная точка уже учитывает проекцию головы и масштаб выхода.
        chestCenter: {
            const recline = trip.dock ? trip.ease((trip.frame - 220) / 35) : 0;
            const flat = trip.dock ? trip.ease((trip.frame - 265) / 55) : 0;
            return Qt.point(320 + trip.direction * (114 * recline + 52 * flat),
                282 - 48 * recline - 94 * flat);
        }
        earTargets: !!surface.preferences.naomi_3d?.ears
        readonly property point local: carry.containsMouse
            ? Qt.point(carry.mouseX - scene.x - trip.headX, carry.mouseY - scene.y - trip.headY)
            : Qt.point(carry.absolute.x - surface.figure.x - trip.headX, carry.absolute.y - surface.figure.y - trip.headY)
        readonly property bool tracking: surface.threeD && (carry.containsMouse || pointer.present)
            && !carry.busy && !carry.pressed && surface.animate
        onTrackingChanged: if (!tracking) leave()
        onLocalChanged: {
            if (!tracking) return;
            const scale = 1044 / surface.figureHeight;
            sample(local.x * scale - 20, local.y * scale - 75);
        }
    }
    Timer {
        id: petHold
        interval: 2700
    }
    FrameAnimation {
        running: surface.threeD && surface.animate
        onRunningChanged: if (!running) petHold.stop()
        onTriggered: {
            strokes.advance(Math.min(frameTime, .08));
            if (carry.pressed || carry.busy) petHold.stop();
            else if (strokes.tracking && strokes.qualified && strokes.quiet < .08 && strokes.intensity > .10)
                petHold.restart();
        }
    }
    NaomiRenderer {
        id: renderer
        stage: trip.active || (perch.umbriel && carry.stationary)
        outputName: surface.shown && surface.wants3D ? surface.visual?.name ?? "" : ""
        // Меняется только область слоя. Размер холста WebEngine постоянный,
        // иначе предыдущая текстура на один кадр сдвигается при вставании.
        readonly property int clearance: Math.ceil(surface.figureHeight * (trip.dock || trip.fade > 0 ? .24 : .065))
        // Оба шага у стены помещаются в холст. Позиция корпуса и
        // опорной ноги должна меняться в одном кадре WebGL.
        bounds: Qt.rect((trip.wall ? carry.homeX : surface.figure.x) - clearance, surface.figure.y,
            Math.ceil(surface.figureHeight * 680 / 1044) + 2 * clearance, surface.figureHeight)
        frame: !outputName ? null : ({
            profile: surface.preferences.naomi_3d,
            emptyDesktop: targets.snapshot.emptyDesktop,
            trip: trip.sample,
            interaction: !!surface.chat?.view || carry.pressed,
            wallpaperAccent: Tokens.wallpaperAccent.toString(),
            reveal: surface.reveal, visible: true, animate: surface.animate, busy: carry.busy,
            grip: carry.dragging && surface.animate,
            swing: carry.roll,
            turn: carry.turn * 30, music: surface.musicPlaying,
            pet: surface.petting, touch: surface.touch,
            cursorNear: !trip.active && strokes.tracking && strokes.onHead,
            gazeX: strokes.tracking ? Math.max(-1, Math.min(1, 2 * strokes.local.x / surface.figureWidth - 1)) : 0,
            gazeY: strokes.tracking ? Math.max(-1, Math.min(1, 2 * strokes.local.y / surface.figureHeight - .38)) : 0,
            speaking: surface.chat?.reaction === "Responding",
            thinking: surface.chat?.reaction === "Thinking",
            reaction: surface.chat?.reaction ?? "Idle"
        })
    }
    PanelWindow { // qmllint disable uncreatable-type
        id: transit
        visible: surface.visible && !surface.threeD && !!surface.travel
        screen: surface.visual
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "hoshira-naomi-transit"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
    }
    Loader {
        id: scene
        parent: transit.visible ? transit.contentItem : surface.contentItem
        width: surface.figureWidth
        height: surface.figureHeight
        x: surface.threeD ? surface.figure.x - carry.windowX : carry.figureX - (transit.visible ? 0 : carry.windowX)
        y: surface.threeD ? surface.figure.y - carry.windowY : carry.figureY - (transit.visible ? 0 : carry.windowY)
        active: surface.shown && !surface.wants3D
        opacity: surface.reveal
        transform: Translate { y: (1 - surface.reveal - .012 * surface.touch) * surface.figureHeight }
        sourceComponent: ModularFigure {
            cursor: pointer.present ? Qt.point(carry.absolute.x - carry.figureX,
                carry.absolute.y - carry.figureY) : Qt.point(-1, -1)
            cursorHere: !carry.pressed && !carry.busy && pointer.present
                && cursor.x >= 0 && cursor.x < width && cursor.y >= 0 && cursor.y < height
            held: carry.held
            swing: carry.swing
            turn: carry.turn
            lean.bounds: surface.figure
            lean.output: Qt.size(surface.sw, surface.sh)
            lean.focus: perch.windowRect
            lean.blocked: carry.busy || carry.pressed || !!surface.chat?.view
            lean.moving: carry.dragging || carry.returning || carry.turn !== 0
                || (carry.turning && carry.target.x !== carry.press.x)
            lean.addressed: (surface.chat?.reaction ?? "Idle") !== "Idle"
            touch: surface.touch
            playing: surface.animate
            base: surface.preferences.naomi_base ?? false
            outfit: surface.preferences.naomi_outfit ?? "cargo"
            upper: surface.preferences.naomi_upper ?? "top"
            ears: surface.preferences.naomi_ears ?? true
            headphones: surface.preferences.naomi_headphones ?? false
            listening: music.listening
        }
    }
    NaomiReactions {
        enabled: surface.animate && !!surface.actor && !surface.actor.software && !carry.busy
        stroke: surface.actor?.stroke ?? null
        state: surface.chat?.reaction ?? "Idle"
    }
    Connections {
        target: carry
        property bool moved: false
        property int button: Qt.NoButton
        property point origin
        function onPressed(event) {
            if (!event.accepted) return;
            if (button !== Qt.NoButton) { moved = true; return; }
            surface.cancelTouch();
            button = event.button;
            origin = Qt.point(event.x, event.y);
            moved = false;
        }
        function onPositionChanged(event) {
            if (button !== Qt.NoButton && Math.hypot(event.x - origin.x, event.y - origin.y) >= 5) moved = true;
        }
        function onDraggingChanged() {
            if (!carry.dragging) return;
            moved = true;
            surface.chat?.aside.offer("carry.started");
        }
        function onPressAndHold() { moved = true; }
        function onAborted() { button = Qt.NoButton; }
        function onCanceled() { button = Qt.NoButton; }
        function onReleased(event) {
            if (button !== event.button) return;
            button = Qt.NoButton;
            if (moved || Math.hypot(event.x - origin.x, event.y - origin.y) >= 5) return;
            if (event.button === Qt.RightButton) surface.chat?.toggle("menu");
            else if (event.button === Qt.LeftButton && surface.animate) tap.restart();
        }
    }
    CarryGesture {
        id: carry
        objectName: "naomi-carry"
        multiOutput: !!surface.link && Quickshell.screens.length > 1
        offset: surface.travel && surface.output ? Qt.point(surface.travel.x - surface.output.x,
            surface.travel.y - surface.output.y) : Qt.point(0, 0)
        onRoute: position => surface.route(position)
        readonly property bool savedLeft: surface.preferences.naomi_dock_left ?? false
        onSavedLeftChanged: dockLeft = savedLeft
        Component.onCompleted: dockLeft = savedLeft
        onDropped: {
            const name = surface.visual?.name;
            if (!surface.link?.ready || !name || surface.travelBlocked) return;
            if (surface.travel) confirmation.start();
            surface.link.send({v: 1, op: "set", key: "preferences",
                value: {naomi_output: name, naomi_dock_left: dockLeft}});
        }
        onAborted: if (!confirmation.running) surface.destination = ""
        poseOrigin: Qt.point(surface.figure.x, surface.figure.y)
        onDraggingChanged: if (dragging) trip.interrupt(true)
        onTurningChanged: if (turning && trip.active) trip.interrupt(false)
        fixedInput: surface.threeD
        hoverEnabled: surface.threeD
        gripHeight: surface.threeD ? .5 - .82 / 2.01 : 24 / 1044
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        width: surface.implicitWidth
        height: surface.figureHeight
        enabled: surface.entered
        animated: surface.animate && surface.interactive
        // The helper reports output-local buffer pixels. The actual window
        // ratio can be fractional even when wl_output.scale is an integer.
        readonly property real ratio: Window.window?.devicePixelRatio || Screen.devicePixelRatio
        absolute: pointer.present ? Qt.point(pointer.position.x / ratio,
            pointer.position.y / ratio) : Qt.point(-1, -1)
        deferPose: surface.lean?.active ?? false
        figureWidth: surface.figureWidth
        rightX: Math.max(0, surface.sw - figureWidth)
        homeY: Math.max(0, surface.sh - surface.figureHeight)
        // Перемещается только видимый слой рендера. Перенастройка слоя
        // захвата на каждом событии блокирует доставку ввода на Umbriel.
        readonly property bool stationary: fixedInput && (dragging || returning)
        windowX: surface.expanded ? 0 : stationary ? grabOrigin.x : Math.max(0, Math.min(surface.sw - surface.implicitWidth, surface.figure.x - surface.padding - surface.seatMargin))
        windowY: surface.expanded ? 0 : stationary ? grabOrigin.y : Math.max(0, Math.min(surface.sh - surface.figureHeight, surface.figure.y))
    }
}
