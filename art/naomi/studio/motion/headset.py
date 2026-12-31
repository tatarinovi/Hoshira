"""Наоми берёт наушники сбоку и подносит к лицу. Обратный ход возвращает их туда же."""
from math import atan2, radians

import bpy
from mathutils import Quaternion, Vector

from .library import LENGTHS, Pose, SIDES, direction, ease, pulse, relaxed, rotation, solve

CHANNELS = ('Phones.Side', 'Phones.Front', 'Phones.Up', 'Phones.Down', 'Phones.Wide')
LENGTH = LENGTHS['Headset.On']
# Запас до полного выпрямления локтя при боковом захвате около 2 см.
SIDE, FRONT, UP, DOWN, WIDE, CLOSE = .290, .249, .062, .492, .068, .034


def install(rig):
    for key in CHANNELS:
        rig[key] = 0.
        rig.id_properties_ui(key).update(min=0., max=1.)
    offsets = ((SIDE, 0, 0), (0, -FRONT, 0), (0, 0, UP), (-CLOSE, 0, -DOWN), (WIDE, 0, 0))
    for obj in bpy.data.collections['12 Headphones'].objects:
        obj.shape_key_add(name='Basis')
        for key, offset in zip(CHANNELS, offsets):
            block = obj.shape_key_add(name=key, from_mix=False)
            for v in block.data:
                d = Vector(offset)
                if key in ('Phones.Down', 'Phones.Wide'):
                    # Дужка гнётся посередине, чашки смещаются целиком.
                    if obj.name.endswith('Band'):
                        d.x *= max(-1., min(1., v.co.x/.09))
                    elif v.co.x < 0:
                        d.x = -d.x
                v.co += d
            driver = block.driver_add('value').driver
            var = driver.variables.new()
            var.name = 'amount'
            var.type = 'SINGLE_PROP'
            var.targets[0].id = rig
            var.targets[0].data_path = f'["{key}"]'
            driver.expression = 'amount'


def orient(axis, towards, palm, normal):
    q = axis.rotation_difference(towards)
    z = towards.normalized()
    a, b = q @ palm, normal
    a = (a-a.project(z)).normalized()
    b = (b-b.project(z)).normalized()
    return Quaternion(z, atan2(z.dot(a.cross(b)), a.dot(b))) @ q


def blend(rest, goal, amount):
    # На обоих концах клипа нужен тот же знак кватерниона, что и в стойке.
    return rest.slerp(-goal if rest.dot(goal) < 0 else goal, amount)


def pose(rig, t):
    p = Pose(rig)
    # Левая рука берёт чашку сбоку. Правая подхватывает вторую
    # перед грудью, после чего обе руки раскрывают дужку.
    carry = ease(t, 31, 55)
    rise = .24*ease(t, 30, 56) + .76*ease(t, 51, 79)
    seat = ease(t, 83, 107)
    spread = pulse(t, 54, 74, 92, 109)
    lateral = 1-carry
    front = (.67+.33*ease(t, 24, 41))*(1-ease(t, 68, 92))
    up, down, wide = rise*(1-seat), 1-rise, .87*spread
    for key, value in zip(CHANNELS, (lateral, front, up, down, wide)):
        p.face(key, value)

    glance = pulse(t, 1, 23, 32, 55)
    nod = 7*pulse(t, 2, 24, 46, 68) + 5*pulse(t, 68, 81, 93, 120)
    p.bone('Root', rotation(), shift=Vector((0, 0, 0)))
    p.bone('Hips', rotation(), shift=Vector((0, 0, -.002-.006*glance)))
    p.bone('Spine', rotation())
    p.bone('Chest', rotation())
    p.bone('Neck', rotation(nod*.3))
    p.bone('Head', rotation(nod*.7))
    base, q = p.world['Head']
    for s, side in SIDES:
        p.leg(side, 0, 0)
        p.bone('Cat'+side, rotation(y=-s*11*spread))
        reach = ease(t, 3, 29) if s > 0 else ease(t, 24, 54)
        release = ease(t-s*3, 113, 152)
        lift = reach*(1-release)
        p.bone('Shoulder'+side, rotation(y=-s*(9-10*lift)))
        upper, fore, hand = (k+side for k in ('UpperArm', 'Forearm', 'Hand'))
        d, e, h = (direction(p.bones[k]) for k in (upper, fore, hand))
        ra, rb, rc = relaxed(p, side, s, rotation(3, s*12), rotation(-8, s*14),
                             rotation(-6, s*16, -s*12))

        # Правая кисть идёт к месту встречи, не пересекая корпус.
        rim = (.124 if s > 0 else .127) + WIDE*wide - CLOSE*down
        x = SIDE*lateral if s > 0 else 0
        cup = Vector((x+s*rim, .012-FRONT*front, -.014-DOWN*down+UP*up))
        transfer = pulse(t, 32, 51, 53, 71)
        axis = Vector((-.24*s*transfer, -1.12+.90*rise+1.18*seat,
                       .32+.8*rise-1.15*lateral-.18*transfer)).normalized()
        open_arm = pulse(t-3*s, 108, 120, 125, 151)
        gap = .030+.04*open_arm+.009*transfer+.006*seat
        wrist = cup + Vector((s*gap, -.070*seat, 0)) - (.051+.014*lateral-.027*seat)*axis
        target = base + q @ (wrist-p.bones['Head'].head_local)
        pole = Vector((s*(1.1-.21*transfer), -.58-.69*rise+.34*lateral-.08*transfer,
                       -.78*(1-rise)-.41*transfer))
        a, b = solve(d, e, target-p.tip('Shoulder'+side), pole, rotation())
        normal = q @ Vector((-s, 0, 0))
        c = orient(h, q @ axis, Vector((0, -1, 0)), normal)
        b = orient(e, b @ e, Vector((0, -1, 0)), normal)
        a = a @ Quaternion(d, radians(-18*s))

        approach = pulse(t, 4, 15, 19, 29) if s > 0 else 0.
        p.bone(upper, rotation(y=-s*(6*open_arm+9*approach)) @ blend(ra, a, lift), absolute=True)
        p.bone(fore, blend(ra.inverted() @ rb, a.inverted() @ b, lift))
        p.bone(hand, blend(rb.inverted() @ rc, b.inverted() @ c, lift))
        p.fingers(side, .27-.14*open_arm-.10*lift)
    p.face('Gaze.X', .64*glance)
    p.face('Gaze.Z', -.74*pulse(t, 0, 17, 43, 65))
    p.face('Face.Blink', max(pulse(t, 36, 39, 40, 44), pulse(t, 89, 96, 105, 116)))
    p.face('Face.SoftSmile', .52*pulse(t, 75, 106, 126, 156))
    return p.keys
