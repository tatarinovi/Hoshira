"""Запекание инерции волос Наоми. Для обычных однослойных Action рига."""
from math import degrees, pi, radians, tanh

import bpy
from mathutils import Euler, Quaternion, Vector


def _motion(rig, curves, frames):
    # Повороты в системе покоя арматуры. Отдельно нужен наклон относительно
    # груди, чтобы затылок и длинная прядь обходили ворот при наклонах.
    channels = {(c.data_path, c.array_index): c for c in curves if not c.mute}
    chain = []
    bone = rig.pose.bones['Head']
    while bone:
        path = bone.path_from_id('rotation_quaternion')
        chain.append((bone.name, bone.bone.matrix_local.to_quaternion(),
                      [channels.get((path, i)) for i in range(4)]))
        bone = bone.parent
    previous = Euler()
    for frame in frames:
        head = Quaternion()
        for name, basis, rotation in reversed(chain):
            q = Quaternion([c.evaluate(frame) if c else float(i == 0)
                            for i, c in enumerate(rotation)])
            head = head @ basis @ q.normalized() @ basis.inverted()
            if name == 'Chest':
                chest = head
        previous = head.to_euler('XYZ', previous)
        relative = (chest.inverted() @ head).to_euler()
        yield Vector(tuple(map(degrees, previous))), tuple(map(degrees, relative))


def _lag(motion, fps, frequency):
    """Разность между откликом затухающей пружины и движением головы."""
    position = motion[0][0].copy()
    velocity = Vector()
    step = 2*pi*frequency / (4*fps)
    for target, _ in motion:
        for _ in range(4):
            velocity += step * (target - position - 1.28*velocity)
            position += step * velocity
        yield position - target


def _angles(motion, fps):
    # Частоты в Гц уменьшаются от коротких прядей к концу длинной.
    springs = [_lag(motion, fps, freq) for freq in (2.9, 2.0, 1.45, 1.25, .87)]
    for (_, (pitch, roll, yaw)), fringe, temple, nape, fall, tip in zip(motion, *springs):
        a = tanh(yaw/28)
        tilt = 8*tanh(roll/8)
        back = min(16, max(0, -pitch))
        turn = min(1, max(0, -yaw/28))
        lift = 11*turn*turn*(3-2*turn) + .66*max(0, pitch)
        x, y, z = (tanh(v/13) for v in fringe)
        angles = {'Fringe': (-.9*abs(z)-.4*abs(x), -1.5*z+.6*y, 1.6*z)}
        for side, sign in (('L', 1), ('R', -1)):
            x, y, z = (tanh(v/17) for v in temple)
            swing = -.4*tilt-1.8*z+1.2*y
            angles['Temple.'+side] = (2*sign*z+1.3*x, sign*min(.3, sign*swing), 2*z)
            x, y, z = (tanh(v/20) for v in nape)
            angles['Nape.'+side] = (2.6*sign*z+1.8*x+.4*back, -.5*tilt+1.8*z+y, 3.8*z)
        angles['Back'] = (back+2*abs(z)+3*abs(a), -.6*tilt+3*z+y, 5.8*z)
        x, y, z = (tanh(v/20) for v in fall)
        # При возврате длинной пряди через плечо ей нужен запас по высоте.
        lift += 7*max(0, -z)
        angles['Fall.R'] = (-2.8*z-lift+1.5*x, -.7*tilt-2*z+y, 3.8*z)
        x, y, z = (tanh(v/25) for v in tip)
        angles['Tip.R'] = (-3*z+1.6*x, -.35*tilt-4.2*z+1.2*y, 4.6*z)
        yield angles


def bake(rig, action):
    """Заменить ключи вращения восьми прядей в замкнутом клипе с покоем по краям."""
    if len(action.slots) != 1 or len(action.layers) != 1 or len(action.layers[0].strips) != 1:
        raise ValueError('Нужен Action с одним слоем, слотом и полосой')
    render = bpy.context.scene.render
    fps = render.fps / render.fps_base
    start, end = map(round, action.frame_range)
    frames = range(start, end+1)
    curves = action.layers[0].strips[0].channelbags[0].fcurves
    motion = list(_motion(rig, curves, frames))
    samples = list(_angles(motion, fps))
    anim = rig.animation_data_create()
    old = anim.action
    try:
        anim.action = action
        for name in samples[0]:
            bone = rig.pose.bones['Hair.'+name]
            basis = bone.bone.matrix_local.to_quaternion()
            values = []
            for frame, sample in zip(frames, samples):
                t = min(1, min(frame-start, end-frame)/(.25*fps))
                fade = t*t*(3-2*t)
                rotation = Euler(tuple(radians(v)*fade for v in sample[name]))
                values.append(basis.inverted() @ rotation.to_quaternion() @ basis
                              if fade else Quaternion())
            for i, axis in enumerate(zip(*values)):
                curve = action.fcurve_ensure_for_datablock(
                    rig, bone.path_from_id('rotation_quaternion'), index=i, group_name=bone.name)
                keys = curve.keyframe_points
                keys.clear()
                keys.add(len(frames))
                for key, frame, value in zip(keys, frames, axis):
                    key.co = frame, value
                    key.interpolation = 'LINEAR'
                curve.update()
    finally:
        anim.action = old
