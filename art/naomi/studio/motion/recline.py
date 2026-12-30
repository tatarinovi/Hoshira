"""Посадка и отдых на спине. Координаты привязаны к месту остановки."""
from math import cos, pi, radians

from mathutils import Quaternion, Vector

from .headset import orient
from .dock import DISTANCE, FLOOR, STOP
from .library import Pose, SIDES, direction, ease, pulse, rotation, solve, swing

TURN = rotation(z=90)
BASE = Vector((DISTANCE, .059, FLOOR))
WRIST = BASE + Vector((-.649, -.302, .030))


def legs(p, t, side, s, phase):
    thigh, shin, foot = ('UpperLeg'+side, 'Shin'+side, 'AnkleFoot'+side)
    hip, q = p.world['Hips']
    socket = hip + q @ (p.bones[thigh].head_local-p.bones['Hips'].head_local)
    # Пятки расходятся в два приёма. Колени остаются по разные стороны таза.
    slip = ease(t-s*1.4, 236, 264)
    tilt = ease(t-s*2, 238, 274)
    open_knee = pulse(t, 200, 233, 249, 275)
    ankle = BASE + Vector((.292*slip, s*(.078+.043*open_knee), .15+.039*tilt-.04*tilt**3))
    # Пока обе стопы несут вес, решаем цепь от подошвы. После посадки
    # поочерёдно расслабляем ноги, сохраняя сгиб коленей.
    release = ease(t, 245, 271)
    if release < 1:
        basis = TURN @ rotation(z=s*8*open_knee)
        a, b = solve(direction(p.bones[thigh]), direction(p.bones[shin]), ankle-socket,
                     Vector((1., s*.29*open_knee, 1.3*ease(t, 215, 246))), basis)
        c = basis @ rotation(-48*tilt)
    if release:
        relax = ease(t-s*4, 267, 329)
        stretch = pulse(phase, 18, 60, 97, 151) if s > 0 else pulse(phase, 271, 326, 357, 413)
        bend = 21 - (7-4*s)*relax - 4*stretch
        spread = (6+s)*relax
        basis = rotation(z=s*spread) @ TURN
        a1 = basis @ rotation(-90-bend)
        b1 = basis @ rotation(-69-(21-bend)*.84-1.4*stretch)
        c1 = basis @ rotation(-69-6*relax+4*stretch) @ rotation(z=s*(13*relax+6*stretch))
        if release < 1:
            a1, b1, c1 = a.slerp(a1, release), b.slerp(b1, release), c.slerp(c1, release)
        a, b, c = a1, b1, c1
    for name, rot in ((thigh, a), (shin, b), (foot, c)):
        p.bone(name, rot, absolute=True)


def support(p, t, palm, a, b, c):
    """Правая ладонь принимает вес у края дока. Кости не растягиваются."""
    shoulder = p.tip('Shoulder.R')
    # Высота цели до общей поправки ground на разворот каблука и подола.
    sink = .009*ease(t, 245, 254) + .009*pulse(t, 257, 269, 275, 296)
    sink += .005*pulse(t, 284, 292, 295, 300)
    wrist = WRIST - Vector((0, 0, sink))
    goal = wrist - shoulder
    u, d = direction(p.bones['UpperArm.R']), direction(p.bones['Forearm.R'])
    limit = u.length + d.length - .004
    # Сглаживаем начало сгиба вблизи предельного выпрямления локтя.
    gap = limit - goal.length
    soft = .024
    slack = (gap+soft)**2/(4*soft) if abs(gap) < soft else max(0., gap)
    end = goal.normalized()*(limit-slack)
    i, j = solve(u, d, end, Vector((-.8, -.22, -.56)), TURN @ rotation(y=-20))
    a = a.slerp(i, palm)
    pronation = -18*pulse(t, 224, 238, 247, 260)
    b = b.slerp(j @ Quaternion(d, radians(pronation)), palm)
    axis = direction(p.bones['Hand.R'])
    # Опускаем кисть на всю ладонь, большой палец уходит в сторону.
    spread = rotation(88, 0, 229) @ rotation(y=-25) @ Quaternion(axis, radians(21))
    c = c.slerp(spread, palm)
    return a, b, c


def resting_arm(p, side, t, phase, breath):
    upper, fore, hand = ('UpperArm'+side, 'Forearm'+side, 'Hand'+side)
    u, v, w = (direction(p.bones[name]) for name in (upper, fore, hand))
    if side == '.R':
        # Правая рука скользит вдоль края и ложится ладонью вниз.
        axis = Vector((.15, -.077, -.091-.022*breath))
        a = swing(TURN @ u, axis) @ TURN @ Quaternion(u, radians(-12))
        b = orient(v, Vector((.22, -.035, -.011-.040*pulse(t, 274, 293, 298, 314))), Vector((0, -1, 0)), Vector((0, 1, -.6)))
        c = orient(w, Vector((.1, .014, -.004)), Vector((0, -1, 0)), Vector((0, .45, -1)))
        return a, b, c

    # Дальняя кисть лежит на животе и поднимается вместе с дыханием.
    shoulder = p.tip('Shoulder.L')
    target = BASE + Vector((-.626, .087, .286+.018*breath))
    a, b = solve(u, v, target-shoulder, Vector((.25, .7, -1)), TURN @ rotation(-90))
    normal = Vector((-.46, -.32, -1))
    b = orient(v, b @ v, Vector((0, -1, 0)), normal)
    c = orient(w, Vector((.013, -.095, -.018)), Vector((0, -1, 0)), normal)
    gesture = pulse(phase, 169, 215, 246, 287)
    if gesture:
        trace = pulse(phase, 210, 232, 239, 259)
        ray = Vector((-.56+.39*trace, -.16, 1))
        aa = swing(a @ u, Vector((.10, .081, .147))) @ a
        bb = orient(v, ray, Vector((0, -1, 0)), Vector((.75, -1, 0)))
        cc = orient(w, Vector((-.42+.5*trace, -.09, 1)), Vector((0, -1, 0)), Vector((1, -.55, 0)))
        a = a.slerp(aa, gesture)
        wrist = (b.inverted() @ c).slerp(bb.inverted() @ cc, pulse(phase, 169, 202, 260, 287))
        b = b.slerp(bb, gesture)
        c = b @ wrist
    return a, b, c


def arms(p, t, side, s, chest, phase, breath):
    arm, fore, hand = ('UpperArm'+side, 'Forearm'+side, 'Hand'+side)

    def chain(bone, x, y, z, twist):
        return rotation(x, s*y, s*z) @ Quaternion(direction(p.bones[bone]), radians(s*twist))

    # Начальная фаза совпадает с последним шагом, включая опережение левой руки.
    brace = ease(STOP, 188, 225)
    lead = ease(STOP, 190, 225) if s > 0 else 0.
    reach = pulse(t, STOP, 222, 224, 250)
    settle = ease(t, 235, 283)
    lift = 9 + 2*brace + 4*lead + 4*reach + 3*settle
    if s < 0:
        lift -= 13*pulse(t, 218, 241, 248, 272)
    p.bone('Shoulder'+side, rotation(y=-s*lift))
    a = chain(arm, 3-29*brace, 8, 0, 16)
    b = chain(fore, -23-37*brace, 15, 0, 44)
    c = chain(hand, -24-39*brace, 17, -4, 68)
    curl = .27+.06*lead
    if s > 0:
        up = chain(arm, -17, 10, 0, 13)
        low = chain(fore, -75, 28, -47, 41)
        palm = chain(hand, -78, 24, -54, 58)
        a0 = a.slerp(up, lead)
        b0 = a0 @ (a.inverted() @ b).slerp(up.inverted() @ low, lead)
        c0 = b0 @ (b.inverted() @ c).slerp(low.inverted() @ palm, lead)
        a = a0.slerp(chain(arm, -38, 0, 0, 16), reach).slerp(up, settle)
        b = b0.slerp(chain(fore, -70, 10, -1, 44), reach).slerp(low, settle)
        c = c0.slerp(chain(hand, -67, 15, -5, 65), reach).slerp(palm, settle)
        lift_off = rotation(-41*pulse(t, 228, 246, 253, 282))
        a, b, c = chest @ a, chest @ lift_off @ b, chest @ lift_off @ c

        curl += .08*settle-.19*ease(t, 304, 331)
        relax = ease(t, 265, 337)
    else:
        a = TURN @ a.slerp(chain(arm, -31, 11, 0, 11), reach)
        b = TURN @ b.slerp(chain(fore, -59, 18, -7, 42), reach)
        c = TURN @ c.slerp(chain(hand, -50, 18, -9, 68), reach)
        palm = ease(t, 202, 234)
        relax = ease(t, 268, 314)
        if palm and relax < 1:
            a, b, c = support(p, t, palm, a, b, c)
        curl = .27*(1-palm)+.18*relax
    if relax:
        qa, qb, qc = resting_arm(p, side, t, phase, breath)
        a, b, c = a.slerp(qa, relax), b.slerp(qb, relax), c.slerp(qc, relax)
    for name, rot in ((arm, a), (fore, b), (hand, c)):
        p.bone(name, rot, absolute=True)
    point = pulse(phase, 182, 210, 245, 269) if s > 0 else 0.
    p.fingers(side, curl+.65*point)
    if point:
        for i, factor in enumerate((.83, 1., .69), 1):
            path = p.rig.pose.bones[f'Index.{i:02}{side}'].path_from_id('rotation_quaternion')
            p.keys[path] = tuple(Quaternion(Vector((1, 0, 0)), radians(-factor*42*curl*(1-point))))


def pose(rig, t):
    # После посадки четыре вдоха за 16 секунд. Первый и последний ключи совпадают.
    phase = max(0, t-360) % 480
    breath = .5-.5*cos(phase*pi/60)
    glance = pulse(phase, 55, 89, 119, 152)+pulse(phase, 337, 368, 395, 435)
    p = Pose(rig)
    pivot = Vector((0, .059, 0))
    p.bone('Root', TURN, shift=pivot-TURN @ pivot+Vector((DISTANCE, 0, 0)))
    down = ease(t, STOP, 250)
    forward = pulse(t, STOP, 217, 219, 251)
    sit = ease(t, 221, 258)
    roll = ease(t, 250, 312)
    lie = ease(t, 261, 323)
    lean = pulse(t, 224, 248, 265, 307)
    # При приседании таз уходит назад, затем переносим вес на правую ладонь.
    retreat = .46*ease(t, STOP, 255) + .092*pulse(t, 217, 234, 236, 259)
    shift = Vector((-.037*lean, retreat, -.002-.798*down+.067*roll-.089*ease(t, 255, 312)))
    tuck = 30*pulse(t, 211, 227, 238, 264)
    twist = 91*roll*(1-ease(t, 255, 266)) + 3*pulse(t, 258, 274, 284, 315)
    pelvis = rotation(6*forward-tuck-36*ease(t, 214, 251)-54*roll, -6*lean) @ rotation(z=-twist)
    weight = pulse(t, 215, 233, 236, 256)
    pitch = 33*forward-23*pulse(t, 215, 230, 238, 263)-36*sit-59*lie+2*breath
    chest = rotation(pitch, -19*lean-42*weight) @ rotation(z=-80*ease(t, 237, 308)*(1-ease(t, 255, 302)))
    yaw = -87*ease(t, 232, 311)*(1-ease(t, 255, 308))-23*lie-39*glance
    head = rotation(13*forward-24*sit-65*ease(t, 270, 330)-2*breath, -10*lean) @ rotation(z=yaw)
    p.bone('Hips', pelvis, shift=shift)
    spine = pelvis.slerp(chest, .48) @ rotation(5*breath)
    p.bone('Spine', pelvis.inverted() @ spine)
    p.bone('Chest', spine.inverted() @ chest)
    final = chest.inverted() @ head
    # Затылок остаётся у опоры при подъёме грудной клетки.
    counter = rotation(-8*breath-5*glance)
    p.bone('Neck', Quaternion().slerp(final, .35) @ counter)
    p.bone('Head', counter.inverted() @ Quaternion().slerp(final, .65))
    for s, side in SIDES:
        legs(p, t, side, s, phase)
        arms(p, t, side, s, TURN @ chest, phase, breath)
        p.bone('Cat'+side, rotation(y=s*5*lie))
    p.face('Gaze.Z', -.4*pulse(t, 152, 183, 218, 254)-.35*pulse(phase, 178, 202, 241, 263))
    p.face('Gaze.X', -.37*pulse(phase, 49, 69, 112, 142)-.28*pulse(phase, 330, 358, 398, 420))
    p.face('Face.Blink', max(pulse(t, f-3, f, f+1, f+5) for f in (219, 286, 400, 504, 670, 766)))
    p.face('Face.SoftSmile', .36*ease(t, 225, 248)+.35*glance)
    return p.keys
