"""Поворот и подход Наоми. Кадр ноль соответствует первому ключу клипа."""
from math import cos, pi, radians, sin, sqrt

from mathutils import Quaternion, Vector

from .library import Pose, SIDES, direction, ease, pulse, rotation, solve


# Касания пяткой от левой ноги. Поворот заканчивается уже в первом шаге.
# Последний шаг приставной, затем вес распределяется между обеими ногами.
CONTACTS = (28, 53, 73, 91, 109, 127, 147, 169)
LANDINGS = (.095, .390, .817, 1.291, 1.768, 2.219, 2.56, 2.56)
PIVOT = Vector((0, .059, 0))

# Продольный профиль платформы Eclipse и высота шарнира над полом.
ANKLE_HEIGHT = .14965
SOLE = ((-.05555, .00037), (-.05284, 0), (.02072, 0),
        (.09054, .00013), (.108, .00062),
        (.155, .00281), (.17970, .00438), (.18257, .00480))


def phase(t):
    for i, (a, b) in enumerate(zip(CONTACTS, CONTACTS[1:])):
        if t <= b:
            return i + (t-a)/(b-a)
    return len(CONTACTS)-1 + (t-CONTACTS[-1])/25


def roll(pitch):
    # Нижняя огибающая подошвы Eclipse, в метрах относительно лодыжки.
    # Пятка и рант скошены, точка опоры переходит на край при перекате.
    a = radians(pitch)
    h = ANKLE_HEIGHT
    dz = max((h-z)*cos(a) + x*sin(a) for x, z in SOLE)-h
    dx = h*sin(a) + (.175 if a > 0 else -.054)*(1-cos(a))
    return dx, dz


def footstep(ankle, s, t, u):
    """Точка опоры неподвижна до толчка. Пятка отрывается раньше носка."""
    pos = ankle.copy()
    yaw = pitch = lift = 0.
    flight = None
    for i in range(0 if s > 0 else 1, len(CONTACTS), 2):
        v = (t-7)/21 if i == 0 else u-i+1
        if v <= -.16:
            break
        width = .084 if i == 0 else .070
        if i >= len(LANDINGS)-2:
            width = abs(ankle.x)
        dest = Vector((LANDINGS[i], ankle.y+s*width, ankle.z))
        scale = (.37, .61, .81, 1., 1., 1., .83, .53)[i]
        # Двойная опора занимает примерно пятую часть шага.
        advance = ease(v, .18, .995)
        pos = dest if advance == 1 else pos.lerp(dest, advance)
        if i == 1:
            pos.y -= .021*pulse(v, .2, .54, .54, .99)
        if i < 2:
            yaw = 90*ease(v, .18, .95)
        pitch += scale*(29*pulse(v, -.16, .39, .39, .83)
                        -10*pulse(v, .64, .94, .94, 1.22))
        lift += (.022 if i > 1 else .042)*pulse(v, .18, .52, .52, 1)
        # В воздухе лодыжка описывает плавную дугу между обоими перекатами.
        if .39 <= v <= .94:
            high = roll(29*scale)[1]
            low = roll(-10*scale)[1]
            flight = high + (low-high)*ease(v, .39, .94)
    dx, dz = roll(pitch)
    if flight is not None:
        dz = flight
    pos += rotation(z=yaw) @ Vector((0, -dx, dz+lift))
    return pos, rotation(pitch, 0, yaw), yaw


def travel(t, u):
    """Плавное ускорение от поворота, замедление перед последней опорой."""
    if u < 0:
        return .5*LANDINGS[0]*ease(t, 11, CONTACTS[0])
    if u >= len(LANDINGS)-1:
        return LANDINGS[-1]
    i = int(u)
    v = u-i
    # Квадратичная кривая проходит через середины соседних отпечатков.
    left = (0., *LANDINGS)[i]
    center, right = LANDINGS[i:i+2]
    return center + .5*((left-center)*(1-v)**2 + (right-center)*v*v)


def arms(p, s, side, t, angle, walk, chest):
    def joint(name, x, y, z, twist):
        axis = direction(p.bones[name+side])
        return rotation(x, s*y, s*z) @ Quaternion(axis, radians(s*twist))

    # Предплечье и кисть догоняют плечо. Перед остановкой готовим опору.
    brace = ease(t, 188, 225)
    lie = ease(t, 190, 225) if s > 0 else 0.
    loose = ease(t, 6, 36)
    ready = ease(t, 160, 193)
    shoulder = -s*(9+.8*walk+2*brace+4*lie)
    p.bone('Shoulder'+side, rotation(y=shoulder))
    reach = s*walk
    arm = joint('UpperArm', 3+14*reach*cos(angle-.17)-29*brace,
                12-3.8*loose-.2*ready, 0, 17-ready)
    fore = joint('Forearm', -8+17*reach*cos(angle-.35)-15*ready-37*brace,
                 14-5*loose+6*ready-1.8*walk, 0, 56-12*ready)
    hand = joint('Hand', -6+12*reach*cos(angle-.67)-18*ready-39*brace,
                 16-2*loose+3*ready, -12+8*ready, 88-20*ready+4*reach*sin(angle-.35))
    a = joint('UpperArm', -17, 10, 0, 13)
    b = joint('Forearm', -75, 28, -47, 41)
    c = joint('Hand', -78, 24, -54, 58)
    p.bone('UpperArm'+side, chest @ arm.slerp(a, lie), absolute=True)
    p.bone('Forearm'+side, (arm.inverted() @ fore).slerp(a.inverted() @ b, lie))
    p.bone('Hand'+side, (fore.inverted() @ hand).slerp(b.inverted() @ c, lie))
    p.fingers(side, .27+walk*(.14+.045*s*sin(angle-.65))+.06*lie)


def pose(rig, t):
    p = Pose(rig)
    u = phase(t)
    angle = u*pi
    walk = pulse(t, 22, 63, 131, 172)
    turn = ease(t, 7, 47)
    root = rotation(z=90*turn)
    shift = PIVOT-root @ PIVOT+Vector((travel(t, u)-.031*walk, 0, 0))
    p.bone('Root', root, shift=shift)
    weight = pulse(t, 5, 17, 157, 184)*sin(angle-.24)
    swing = walk*cos(angle)
    hip = rotation(0, -2.2*weight, -6*swing)
    chest = rotation(4.1*walk, 2.8*weight, 5*swing+10*pulse(t, 3, 16, 28, 45))
    head = rotation(.76*walk*sin(2*angle-.4)+3.6*pulse(t, 94, 161, 171, 193), .64*weight,
                    19*pulse(t, 1, 14, 23, 42)-3*walk)
    # Предел разгибания обеих ног определяет высоту таза.
    origin = shift+root @ p.bones['Hips'].head_local
    sway = .036*weight
    origin += root @ Vector((sway, 0, 0))
    # На коротком выходе из поворота нужен меньший ход таза. К середине
    # опоры почти выпрямляем ногу, сохраняя запас для следующих шагов.
    depth = walk*(1-.36*pulse(t, 32, 49, 56, 71))
    drop = .002 + .012*sin(pi*turn)**2 + depth*(.012+.009*cos(2*angle-.36))
    legs = []
    for s, side in SIDES:
        thigh, shin = ('UpperLeg'+side, 'Shin'+side)
        ankle = p.bones['AnkleFoot'+side].head_local
        target, shoe, yaw = footstep(ankle, s, t, u)
        point = origin + root @ hip @ (p.bones[thigh].head_local-p.bones['Hips'].head_local)
        a, b = direction(p.bones[thigh]), direction(p.bones[shin])
        distance = point-target
        limit = sqrt((a.length+b.length-.00135)**2-distance.x**2-distance.y**2)
        # Плавно подхватываем ограничение длины, сохраняя мягкий сгиб колена.
        margin = distance.z-limit-drop
        drop += .5*(margin+sqrt(margin**2+(.0025*walk)**2))
        legs.append((s, side, target, point, shoe, yaw, a, b))
    p.bone('Hips', hip, shift=Vector((sway, 0, -drop)))
    spine = hip.slerp(chest, .48)
    p.bone('Spine', hip.inverted() @ spine)
    p.bone('Chest', spine.inverted() @ chest)
    final = chest.inverted() @ head
    p.bone('Neck', Quaternion().slerp(final, .35))
    p.bone('Head', Quaternion().slerp(final, .65))
    for s, side, target, point, shoe, yaw, a, b in legs:
        heading = .24*yaw+.76*90*turn+s*4*walk
        knee = rotation(z=heading)
        pole = Vector((sin(radians(heading)), -cos(radians(heading)), 0))
        upper, lower = solve(a, b, target-point+Vector((0, 0, drop)), pole, knee)
        # Небольшой наружный разворот бедра без смещения колена и опоры.
        upper = upper @ Quaternion(a, radians(-s*11.5*pulse(t, 5, 16, 152, 173)))
        for name, q in (('UpperLeg', upper), ('Shin', lower), ('AnkleFoot', shoe)):
            p.bone(name+side, q, absolute=True)
        p.bone('Cat'+side, rotation(y=s*3*walk*sin(angle-.4)))
        arms(p, s, side, t, angle, walk, root @ chest)
    p.face('Gaze.X', .61*pulse(t, 0, 7, 24, 39))
    p.face('Gaze.Z', -.4*pulse(t, 152, 183, 218, 254))
    p.face('Face.Blink', max(pulse(t, f-3, f, f+1, f+5) for f in (33, 126)))
    return p.keys


def check(bones, t):
    """После запекания сверяем обе лодыжки, направление и опору ботинок."""
    u = phase(t)
    gaps = []
    for s, side in SIDES:
        foot = bones['AnkleFoot'+side]
        target, shoe, _ = footstep(foot.bone.head_local, s, t, u)
        assert (foot.head-target).length < 1e-5, (t, side, foot.head, target)
        assert (foot.tail-target-shoe @ direction(foot.bone)).length < 1e-5, (t, side)
        transform = foot.matrix @ foot.bone.matrix_local.inverted()
        gap = min((transform @ (foot.bone.head_local+Vector((0, -x, z-ANKLE_HEIGHT)))).z
                  for x, z in SOLE) + 1.55465
        assert gap > -1e-5, (t, side, gap)
        gaps.append(gap)
    assert min(gaps) < 1e-5, (t, gaps)
    if 1 < u < 6 and abs(u%1-.5) < .01:
        side = '.L' if int(u)%2 == 0 else '.R'
        thigh, shin = bones['UpperLeg'+side], bones['Shin'+side]
        bend = (thigh.tail-thigh.head).angle(shin.tail-shin.head)
        assert radians(5) < bend < radians(14), (t, side, bend)
    if t in CONTACTS[2:6]:
        # На ударе пятки разноимённая рука должна быть впереди.
        legs = bones['AnkleFoot.L'].head.x-bones['AnkleFoot.R'].head.x
        hands = bones['Hand.L'].head.x-bones['Hand.R'].head.x
        assert legs*hands < -.05, (t, legs, hands)
