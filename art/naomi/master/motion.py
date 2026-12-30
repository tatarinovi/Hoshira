"""Два теста с общей кинематикой для парного сравнения в просмотрщике."""
from math import acos, atan2, degrees, hypot, pi, sin
from pathlib import Path
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import assemble
import naomi_rig as body


def ease(f, a, b):
    t = min(1., max(0., (f - a) / (b - a)))
    return t*t*(3 - 2*t)


def snap(rig, f):
    body.body_pose(rig, 1)
    turn = (47*ease(f, 13, 23) - 92*ease(f, 49, 64)
            + 45*ease(f, 92, 102) + 28*(ease(f, 116, 124) - ease(f, 133, 142)))
    body.rotate(rig, 'Neck', body.Z, turn*.31)
    body.rotate(rig, 'Head', body.Z, turn*.69)
    for sign, side in body.SIDES:
        k = f - sign*2
        twitch = ease(k, 23, 27)-ease(k, 27, 36)+ease(k, 64, 68)-ease(k, 68, 80)
        body.rotate(rig, 'Cat'+side, body.Y, sign*(4.5*twitch + .035*turn))


def step(rig, f):
    seat = max(0., min(1., (f-97)/30, (174-f)/28))
    body.body_pose(rig, 181-30*seat)
    if seat > 0:
        return
    turn = ease(f, 5, 23) - ease(f, 30, 52)
    forward, back = ease(f, 41, 61), ease(f, 71, 92)
    stride = forward-back
    for name, angle in [('Spine', 13*turn-4*stride), ('Chest', 15*turn-6*stride),
                        ('Neck', 10*turn+4*stride), ('Head', 11*turn+6*stride)]:
        body.rotate(rig, name, body.Z, angle)
    if not stride:
        return
    # Две дуги переноса стопы. На фазе опоры подошва параллельна полу.
    lift = sin(pi*forward)**2 + sin(pi*back)**2
    offset = Vector((0., -.096*stride, -.012*stride-.004*lift))
    rig.pose.bones['Hips'].location = rig.data.bones['Hips'].matrix_local.to_3x3().transposed() @ offset
    for s, side in body.SIDES:
        bones = [rig.data.bones[name+side] for name in ('UpperLeg', 'Shin')]
        thigh, calf = [b.tail_local-b.head_local for b in bones]
        end = thigh+calf-offset
        if s == 1:
            end += Vector((0, -.203*stride, .063*lift))
        a, b, d = (hypot(v.y, v.z) for v in (thigh, calf, end))
        def phi(v):
            return atan2(v.y, -v.z)
        def bend(l, other):
            return acos(max(-1., min(1., (l*l+d*d-other*other)/(2*l*d))))
        alpha = degrees(phi(end)-bend(a,b)-phi(thigh))
        beta = degrees(phi(end)+bend(b,a)-phi(calf))
        for bone, angle in (('UpperLeg', alpha), ('Shin', beta-alpha), ('AnkleFoot', -beta),
                            ('UpperArm', s*14*stride), ('Forearm', -9*stride)):
            body.rotate(rig, bone+side, body.X, angle)


def build(rig):
    assemble.actions(rig, {'Snap': snap, 'Step': step})
    for name in ('QC.Snap','QC.Step'):
        comparison = bpy.data.actions[name].copy()
        comparison.name = name+'.Off'
        comparison.use_fake_user = True
