"""Посадка и отдых на правом боку. Координаты привязаны к месту остановки."""
from math import asin, atan2, degrees, radians, sqrt

from mathutils import Quaternion, Vector

from .dock import DISTANCE, FLOOR, STOP
from .library import Pose, SIDES, direction, ease, pulse, rotation, solve, swing

TURN = rotation(z=90)
BASE = Vector((DISTANCE, .059, FLOOR))
WRIST = BASE + Vector((-.649, -.302, .030))


def legs(p, t, side, s):
    thigh, shin, foot = ('UpperLeg'+side, 'Shin'+side, 'AnkleFoot'+side)
    hip, q = p.world['Hips']
    socket = hip + q @ (p.bones[thigh].head_local-p.bones['Hips'].head_local)
    # Пятки расходятся в два приёма. Колени остаются по разные стороны таза.
    slip = ease(t-s*2, 220, 266)
    tilt = ease(t-s*3, 236, 274)
    open_knee = pulse(t, 200, 233, 249, 275)
    ankle = BASE + Vector((.292*slip, s*(.078+.043*open_knee), .15+.039*tilt-.04*tilt**3))
    # Пока обе стопы несут вес, решаем цепь от подошвы. После посадки
    # бёдра ложатся на бок, верхнее колено уходит дальше вперёд.
    roll = ease(t, 258, 316)
    release = ease(t, 245, 271)
    if release < 1:
        basis = TURN @ rotation(z=s*8*open_knee)
        a, b = solve(direction(p.bones[thigh]), direction(p.bones[shin]), ankle-socket,
                     Vector((1., s*.135*open_knee, 1.3*ease(t, 215, 246))), basis)
        c = basis @ rotation(-48*tilt)
    if release:
        frame = TURN @ rotation(-90) @ rotation(z=-96*roll)

        def bend(flex, dip):
            return rotation(y=dip*roll) @ frame @ rotation(-flex)

        a1 = bend(21+(10+13*s)*roll, 13+s) @ rotation(z=9*s*roll)
        b1 = bend(-21+(4-3*s)*roll, 5+5*s+4*pulse(t, 277, 292, 297, 318))
        c1 = bend(-21+(10-6*s)*roll, 4+4*s)
        if release < 1:
            a1, b1, c1 = a.slerp(a1, release), b.slerp(b1, release), c.slerp(c1, release)
        a, b, c = a1, b1, c1
    for name, rot in ((thigh, a), (shin, b), (foot, c)):
        p.bone(name, rot, absolute=True)


def support(p, t, palm, tuck, a, b, c):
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
    extension = 88-18*pulse(t, 219, 234, 239, 245)
    spread = rotation(extension, 0, 229) @ rotation(y=-25) @ Quaternion(axis, radians(21))
    c = c.slerp(spread, palm)
    if not tuck:
        return a, b, c

    # При переносе веса на локоть запястье движется по дуге перед лицом.
    slide = ease(t, 283, 297)
    z = max(-.172, FLOOR+.036-shoulder.z)
    reach_side = sqrt(u.length_squared-z*z)
    q = swing(u, Vector((-.18*reach_side, -.984*reach_side, z))) @ Quaternion(u, radians(15))
    a = a.slerp(q, slide)
    elbow = shoulder + a @ u
    delta = wrist - elbow
    # Пока локоть опускается, пальцы скользят по краю без упора кончиками.
    height = delta.z + .053*ease(t, 291, 301) - .008*ease(t, 301, 321)
    azimuth = atan2(delta.y, delta.x)*(1-tuck) - radians(213)*tuck
    ray = rotation(y=-degrees(asin(height/d.length)), z=degrees(azimuth))
    fore = ray @ rotation(x=-102+65*tuck) @ swing(d, Vector((1, 0, 0)))
    b = b.slerp(fore, ease(t, 281, 298))
    hand = rotation(88+2*tuck, 0, 229-185*ease(t, 278, 319)) @ rotation(y=-25)
    c = hand @ Quaternion(axis, radians(21-196*ease(t, 290, 320)))
    return a, b, c


def arms(p, t, side, s, chest):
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

        # Локоть опускается, кисть остаётся перед поясом.
        def rest(name, q, vec):
            turn = swing(q @ direction(p.bones[name]), Vector(vec))
            return q.slerp(turn @ q, ease(t, 290, 325))

        a = rest(arm, a, (.155, -.045, .105))
        b = rest(fore, b, (.142, -.14, -.135))
        c = rest(hand, c, (.085, -.009, -.048))
        curl += .08*settle
    else:
        a = TURN @ a.slerp(chain(arm, -31, 11, 0, 11), reach)
        b = TURN @ b.slerp(chain(fore, -59, 18, -7, 42), reach)
        c = TURN @ c.slerp(chain(hand, -50, 18, -9, 68), reach)
        palm = ease(t, 211, 243)
        tuck = ease(t, 281, 320)
        if palm:
            a, b, c = support(p, t, palm, tuck, a, b, c)
        curl = .27*(1-palm)+.18*tuck
    for name, rot in ((arm, a), (fore, b), (hand, c)):
        p.bone(name, rot, absolute=True)
    p.fingers(side, curl)


def pose(rig, t):
    p = Pose(rig)
    pivot = Vector((0, .059, 0))
    p.bone('Root', TURN, shift=pivot-TURN @ pivot+Vector((DISTANCE, 0, 0)))
    down = ease(t, STOP, 250)
    forward = pulse(t, STOP, 217, 219, 251)
    sit = ease(t, 221, 258)
    roll = ease(t, 250, 312)
    lie = ease(t, 261, 323)
    lean = pulse(t, 224, 248, 265, 307)
    shift = Vector((-.037*lean, .46*ease(t, STOP, 255), -.002-.798*down+.067*roll))
    pelvis = rotation(6*forward-36*ease(t, 214, 251)-54*roll, -6*lean) @ rotation(z=-91*roll)
    weight = pulse(t, 222, 241, 247, 267)
    chest = rotation(33*forward-36*sit-59*lie, -19*lean-16*weight) @ rotation(z=-80*ease(t, 237, 308))
    head = rotation(13*forward-24*sit-69*ease(t, 270, 330), -10*lean) @ rotation(z=-87*ease(t, 232, 311))
    p.bone('Hips', pelvis, shift=shift)
    spine = pelvis.slerp(chest, .48)
    p.bone('Spine', pelvis.inverted() @ spine)
    p.bone('Chest', spine.inverted() @ chest)
    final = chest.inverted() @ head
    p.bone('Neck', Quaternion().slerp(final, .35))
    p.bone('Head', Quaternion().slerp(final, .65))
    for s, side in SIDES:
        legs(p, t, side, s)
        arms(p, t, side, s, TURN @ chest)
        p.bone('Cat'+side, rotation(y=s*5*lie))
    p.face('Gaze.Z', -.4*pulse(t, 152, 183, 218, 254))
    p.face('Face.Blink', max(pulse(t, f-3, f, f+1, f+5) for f in (219, 286)))
    p.face('Face.SoftSmile', .36*ease(t, 225, 248))
    p.face('Face.Content', ease(t, 302, 333))
    return p.keys
