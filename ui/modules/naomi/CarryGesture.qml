pragma ComponentBehavior: Bound
import QtQuick

// All motion is local to one output, in logical pixels. Keep the figure's
// home separate from the transient grip and flight back to it.
MouseArea {
    id: carry
    required property real rightX
    required property real homeY
    required property real windowX
    required property real windowY
    required property real figureWidth
    required property bool animated
    required property point absolute
    // Сначала снять опору. Во время выхода захват остаётся под указателем,
    // а руки начинают подниматься только после возврата фронтального рига.
    property bool deferPose: false
    property real gripHeight: 24 / 1044

    // This item outlives the scene loader. Keep the preferred corner when
    // overview, privacy or fullscreen temporarily hide the figure.
    property bool dockLeft: false
    readonly property real homeX: dockLeft ? 0 : rightX
    property int owner: Qt.NoButton
    // Отдельная поверхность ввода 3D остаётся на месте до конца жеста.
    property bool fixedInput: false
    property bool trackingOutput: false
    property point press
    property point grabOrigin
    // grabOrigin и press всегда относятся к исходному выходу.
    // Смещение переводит отсчёт в локальные координаты цели.
    property point offset: Qt.point(0, 0)
    property point poseOrigin: Qt.point(homeX, homeY)
    property point pickup
    property bool multiOutput: false
    signal route(point position)
    signal dropped()
    signal aborted()
    property point target
    property point start
    property point location
    property bool dragging: false
    property bool returning: false
    property real elapsed: 0
    property real duration: 0
    property real rise: 0
    property real sampledX: 0
    property real releaseLift: 0
    readonly property CarrySwing pendulum: CarrySwing {}
    readonly property real swing: animated && (dragging || returning) ? pendulum.value * (returning ? ease((duration-elapsed)/.2) : 1) : 0
    readonly property real roll: swing * (dragging ? ease(elapsed/.34) : releaseLift)
    property real turn: 0
    property real turnFrom: 0
    readonly property bool turning: owner === Qt.RightButton
    readonly property bool busy: dragging || returning || turning || turn !== 0
    readonly property bool held: animated && !deferPose && (dragging || (returning && elapsed < .075))
    readonly property int figureX: Math.round(busy ? location.x : homeX)
    readonly property int figureY: Math.round(busy ? location.y : homeY)
    acceptedButtons: animated ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
    preventStealing: true

    function reset(): void {
        owner = Qt.NoButton;
        dragging = false;
        returning = false;
        turn = 0;
        pendulum.reset();
        releaseLift = 0;
        trackingOutput = false;
        aborted();
    }
    onEnabledChanged: if (!enabled) reset()
    onRightXChanged: if (!dragging) reset()
    onHomeYChanged: if (!dragging) reset()
    onAnimatedChanged: reset()
    onPressed: event => {
        // The first pressed button owns this gesture until its own release.
        if (owner !== Qt.NoButton) return;
        if (busy) {
            event.accepted = false;
            return;
        }
        grabOrigin = Qt.point(windowX, windowY);
        press = target = Qt.point(grabOrigin.x + event.x, grabOrigin.y + event.y);
        sampledX = press.x;
        location = poseOrigin;
        pickup = Qt.point((press.x - location.x) / figureWidth, (press.y - location.y) / height);
        trackingOutput = false;
        owner = event.button;
    }
    onPositionChanged: event => {
        if (owner === Qt.NoButton || !pressed || trackingOutput) return;
        // Niri's implicit grab stays relative to the original layer origin,
        // even after several commits changing its current margins.
        const position = Qt.point(grabOrigin.x + event.x, grabOrigin.y + event.y);
        if (!turning && !dragging && Math.hypot(position.x - press.x, position.y - press.y) >= 5) {
            elapsed = 0;
            dragging = true;
        }
        if (dragging && multiOutput) route(position);
        target = Qt.point(position.x - offset.x, position.y - offset.y);
        // В 2.5D при смене выхода новый слой уже видим до следующего тика.
        // Сразу переводим фигуру в ту же систему координат, что и курсор.
        if ((fixedInput || multiOutput) && dragging) location = gripPosition();
    }
    // A layer-surface move may still be waiting for its compositor commit.
    // Once a fresh output-local sample arrives, ignore the old window's
    // relative motion events. The native grab alone also works without it.
    onAbsoluteChanged: {
        trackingOutput = !fixedInput && !multiOutput && dragging && absolute.x >= 0 && absolute.y >= 0;
        if (trackingOutput) target = absolute;
    }
    function release(drop: bool): void {
        if (turning) {
            // The renderer wraps every twelve 30° steps. The equivalent
            // signed angle brings the figure back along the shorter arc.
            turnFrom = turn - Math.round(turn / 12) * 12;
            turn = turnFrom;
            elapsed = 0;
            duration = .18 + .04 * Math.abs(turnFrom);
        }
        owner = Qt.NoButton;
        if (!dragging) return;
        if (!drop && multiOutput) {
            reset();
            return;
        }
        if (drop && enabled) {
            // A final move may arrive between the last frame and release.
            // Compare the two centre points, keeping the old side on a tie.
            location = gripPosition();
            if (location.x * 2 !== rightX) dockLeft = location.x * 2 < rightX;
            dropped();
        }
        if (!animated || !enabled) {
            reset();
            return;
        }
        releaseLift = ease(elapsed/.34);
        start = location;
        const distance = Math.hypot(homeX - start.x, homeY - start.y);
        duration = .49 + Math.min(.41, distance / (height * 6));
        rise = Math.min(homeY / 4, height * .32, distance * .18);
        elapsed = 0;
        returning = true;
        dragging = false;
    }
    onReleased: event => {
        if (event.button !== owner) return;
        if (dragging && multiOutput) {
            const position = Qt.point(grabOrigin.x + event.x, grabOrigin.y + event.y);
            route(position);
            target = Qt.point(position.x - offset.x, position.y - offset.y);
        }
        release(true);
    }
    onCanceled: release(false)

    function ease(t: real): real {
        return t >= 1 ? 1 : t * t * (3 - 2 * t);
    }
    function gripPosition(): point {
        // Start exactly where the press occurred. As the arms rise,
        // transfer the grip to (210, 24) in the 420 x 1044 canvas.
        const t = animated ? ease(elapsed / .34) : 0;
        // Clamp the grip to this output. The feet may briefly hang past
        // its bottom edge while the hands stay attached to the pointer.
        const x = Math.max(0, Math.min(rightX + figureWidth - 1, target.x));
        const y = Math.max(0, Math.min(homeY + height - 1, target.y));
        return Qt.point(x - pickup.x * figureWidth * (1 - t) - figureWidth / 2 * t,
            y - pickup.y * height * (1 - t) - height * gripHeight * t);
    }
    function tick(dt: real): void {
        if (turning) {
            if (deferPose) return;
            // One horizontal figure-height per revolution. Stay unwrapped
            // during a drag so passing the rear view never reverses motion.
            const goal = 12 * (press.x - target.x) / Math.max(1, height);
            const delta = (goal - turn) * (1 - Math.exp(-dt / .057));
            turn = Math.abs(turn - goal) < .001 ? goal :
                turn + Math.max(-48 * dt, Math.min(48 * dt, delta));
            return;
        }
        elapsed = dragging && deferPose ? 0 : elapsed + dt;
        if (turn !== 0) {
            turn = turnFrom * (1 - ease(elapsed / duration));
            return;
        }
        if (dragging) {
            // Измеряем путь до смены системы координат. Подъём рук,
            // смена масштаба и движение слоя не возбуждают маятник.
            const x = target.x + offset.x;
            if (animated && !deferPose && dt > 0)
                pendulum.advance((x - sampledX) / Math.max(1, height), dt, false);
            if (dt > 0) sampledX = x;
            location = gripPosition();
        } else if (returning) {
            pendulum.advance(0, dt, true);
            const t = ease(elapsed / duration);
            location = Qt.point(start.x + (homeX - start.x) * t,
                start.y + (homeY - start.y) * t - 4 * rise * t * (1 - t));
            if (t >= 1) reset();
        }
    }
    FrameAnimation {
        running: carry.busy
        onTriggered: carry.tick(carry.turning || carry.turn !== 0 ? Math.min(.05, frameTime) : frameTime)
    }
}
