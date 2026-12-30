"""Независимые пряди Наоми. Запекание однослойных клипов с покоем по краям."""
from math import degrees, pi, radians, tanh

import bpy
import numpy as np
from mathutils import Euler, Quaternion, Vector


# В системе головы позы покоя, мм. Не меняем матрицы существующих костей.
# Развилки чёлки и каскада позволяют отдельно укладывать внутренний слой.
BRANCHES = {
    'Wisp': ('Fringe', (-7, -87, 39), (-18, -78, 2)),
    'Sweep': ('Fringe', (-62, -75, 31), (-107, -29, -8)),
    'Part.L': ('Fringe', (48, -71, 62), (89, 6, 20)),
    'TempleTip.L': ('Temple.L', (71, -33, -48), (49, -27, -92)),
    'TempleTip.R': ('Temple.R', (-70, -39, -17), (-56, -50, -43)),
    'NapeTip.L': ('Nape.L', (78, 78, -68), (45, 39, -110)),
    'NapeTip.R': ('Nape.R', (-78, 80, -64), (-48, 46, -109)),
    'BackTip': ('Back', (0, 123, -71), (-8, 64, -124)),
    'Inner.R': ('Fall.R', (-88, -24, -95), (-55, -56, -150)),
    'End.R': ('Tip.R', (-77, -63, -182), (-25, -84, -227)),
    'Middle.R': ('Tip.R', (-66, -53, -155), (-36, -77, -207)),
}


def _smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def _weights(name, points):
    """Одинаковое поле весов для основы и тонкого штриха над ней."""
    _, y, z = points.T
    # Мягкий валик и полоска над ним остаются неподвижны при обеих
    # посадках. Запас захватывает грани, пересекающие границу пятна.
    free = _smooth(48, 65, np.hypot(y-12, (z+14)/1.157))
    if 'Fringe' in name:
        tip = 'Wisp' if 'Wisp' in name else 'Part.L' if 'Part' in name else 'Sweep'
        root = _smooth(79, 28, z)
        blend = _smooth(50, 8, z) if tip != 'Part.L' else _smooth(75, 31, z)
        chain = {'Fringe': 1-blend, tip: blend}
    elif 'Temple' in name or 'Cheek' in name:
        side = '.R' if 'Right' in name or 'Cheek' in name else '.L'
        root = _smooth(17, -28, z) if side == '.R' else _smooth(8, -52, z)
        blend = _smooth(-6, -37, z) if side == '.R' else _smooth(-36, -73, z)
        chain = {'Temple'+side: 1-blend, 'TempleTip'+side: blend}
    elif ('Cascade' in name or 'Crown.Right' in name and not name.endswith('04')
          or 'Flyaway.Right' in name):
        # Короткий завиток начинается ниже чашки, на середине каскада.
        root = _smooth(-73 if name.endswith('Flick') else -38, -97, z)
        if any(word in name for word in ('Long', 'Middle', 'Flick', 'Filament')):
            middle = 'Middle' in name
            blend = _smooth(-101, -153, z)
            tip = _smooth(-142, -190, z) if middle else _smooth(-160, -210, z)
            chain = {'Fall.R': 1-blend, 'Tip.R': blend*(1-tip),
                     'Middle.R' if middle else 'End.R': blend*tip}
        else:
            blend = _smooth(-85, -138, z)
            chain = {'Fall.R': 1-blend, 'Inner.R': blend}
    else:
        root = _smooth(0, -68, z)
        blend = _smooth(-46, -99, z)
        if 'Left' in name and 'Fall' not in name:
            a, b = 'Nape.L', 'NapeTip.L'
        elif 'Right' in name or 'Fold' in name:
            a, b = 'Nape.R', 'NapeTip.R'
        else:
            a, b = 'Back', 'BackTip'
        chain = {a: 1-blend, b: blend}

    weight = free*root
    rows = {'Head': 1-weight}
    if 'Fall.R' in chain:
        # Поддержка грудью нелинейно нарастает ниже скулы. На конце
        # остаётся 40% влияния свободного звена.
        support = .60*_smooth(-65, -203, z)
        rows['Chest'] = weight*support
        weight = weight*(1-support)
    rows.update({'Hair.'+bone: weight*v for bone, v in chain.items()})
    return rows


def build(rig):
    """Дополнить арматуру RC4 и заменить только привязку волос."""
    if any('Hair.'+name in rig.data.bones for name in BRANCHES):
        raise ValueError('Дополнительные кости волос уже есть в арматуре')
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    collection = rig.data.collections['Hair']
    bpy.ops.object.mode_set(mode='EDIT')
    try:
        bones = rig.data.edit_bones
        for name, (parent, head, tail) in BRANCHES.items():
            bone = bones.new('Hair.'+name)
            bone.head, bone.tail = Vector(head)*.001, Vector(tail)*.001
            bone.parent = bones['Hair.'+parent]
            bone.align_roll(Vector((0, 1, 0)))
            collection.assign(bone)
    finally:
        bpy.ops.object.mode_set(mode='OBJECT')
    for name in BRANCHES:
        pb = rig.pose.bones['Hair.'+name]
        pb.bone.color.palette = 'THEME06'
        pb.rotation_mode = 'QUATERNION'
        pb.lock_location = pb.lock_scale = (True,)*3

    for obj in bpy.data.collections['03 Hair'].objects:
        if obj.name in ('Hair.Scalp', 'Hair.Temple.Back'):
            continue
        points = np.empty((len(obj.data.vertices), 3), dtype='f')
        obj.data.vertices.foreach_get('co', points.ravel())
        rows = _weights(obj.name.replace('.Silk', ''), points.astype(float)*1000)
        if obj.name in ('Hair.Nape.Center', 'Hair.Fall.Center'):
            # Отводим две внутренние пряди по нормали ворота, с запасом
            # на толщину обеих обводок. Ключ не зависит от наушников.
            obj.shape_key_add(name='Basis', from_mix=False)
            key = obj.shape_key_add(name='Collar.Clearance', from_mix=False)
            fade = _smooth(-.081, -.109, points[:, 2])
            points[:, 1] += .00325*fade
            points[:, 2] += .00130*fade
            key.data.foreach_set('co', points.ravel())
            key.value = 1.
        for group in list(obj.vertex_groups):
            if group.name in rig.data.bones:
                obj.vertex_groups.remove(group)
        for name, weights in rows.items():
            indices = np.flatnonzero(weights > 1e-7)
            if len(indices):
                group = obj.vertex_groups.new(name=name)
                for idx in indices:
                    group.add([int(idx)], float(weights[idx]), 'REPLACE')
    bpy.context.view_layer.update()


def _motion(rig, curves, frames):
    # Каналы читаем без проигрывания сцены. Сдвиг таза при шаге передаётся
    # до головы. Ограничения и IK туловища должны быть запечены заранее.
    channels = {(c.data_path, c.array_index): c for c in curves if not c.mute}

    def keys(bone, path, n):
        return [channels.get((bone.path_from_id(path), i)) for i in range(n)]

    chain = []
    bone = rig.pose.bones['Head']
    while bone:
        q = bone.bone.matrix_local.to_quaternion()
        chain.append((bone.name, bone.bone.head_local.copy(), q,
                      keys(bone, 'rotation_quaternion', 4), keys(bone, 'location', 3)))
        bone = bone.parent
    previous = Euler()
    for frame in frames:
        head, origin = Quaternion(), Vector()
        for name, pivot, basis, rotation, translation in reversed(chain):
            origin += head @ (pivot + basis @ Vector([c.evaluate(frame) if c else 0
                                                       for c in translation]))
            q = Quaternion([c.evaluate(frame) if c else float(i == 0)
                            for i, c in enumerate(rotation)])
            head = head @ basis @ q.normalized() @ basis.inverted()
            origin -= head @ pivot
            if name == 'Chest':
                chest = head
        previous = head.to_euler('XYZ', previous)
        relative = (chest.inverted() @ head).to_euler()
        yield (Vector(tuple(map(degrees, previous))), tuple(map(degrees, relative)),
               origin*1000, head)


def _lag(motion, fps, frequency, damping):
    """Подшаги пружины с плавной целью. Сдвиг учитываем по ускорению."""
    turn, _, point, _ = motion[0]
    angle = turn.copy()
    speed, shift, velocity, last = Vector(), Vector(), Vector(), Vector()
    step = 2*pi*frequency / (4*fps)
    for target, _, position, head in motion:
        delta = position-point
        # Импульс от изменения скорости опоры за кадр в единицах пружины.
        velocity -= (delta-last)/step/4
        for sub in range(1, 5):
            speed += step*(turn.lerp(target, sub*.25)-angle-2*damping*speed)
            angle += step*speed
            velocity -= step*(shift+2*damping*velocity)
            shift += step*velocity
        turn, point, last = target, position, delta
        x, y, z = angle-target
        dx, dy, dz = head.inverted() @ shift
        yield Vector((x+.5*dy-.12*dz, y-.5*dx, z))


def _angles(motion, fps, enabled):
    # Частоты, Гц, и коэффициенты демпфирования. Независимые затухающие
    # отклики корней, середины и свободных концов в системе покоя головы.
    tuning = {
        'Fringe': (4.2, .78), 'Wisp': (3.35, .59), 'Sweep': (2.67, .7), 'Part.L': (3.7, .73),
        'Temple.L': (2.6, .72), 'TempleTip.L': (1.94, .58),
        'Temple.R': (3.56, .8), 'TempleTip.R': (2.92, .61),
        'Nape.L': (2.23, .68), 'NapeTip.L': (1.77, .55),
        'Nape.R': (1.98, .7), 'NapeTip.R': (1.49, .62),
        'Back': (2.12, .77), 'BackTip': (1.51, .51),
        'Fall.R': (1.83, .72), 'Inner.R': (1.45, .6), 'Tip.R': (1.23, .61),
        'Middle.R': (1.09, .55), 'End.R': (.91, .51),
    }
    springs = {name: _lag(motion, fps, *p) for name, p in tuning.items()}
    for _, (pitch, roll, yaw), _, _ in motion:
        def sample(name, scale=16):
            lag = next(springs[name]) if enabled else Vector()
            return tuple(tanh(v/scale) for v in lag)

        angles = {}
        for name, strength in [('Fringe', .65), ('Wisp', 1.), ('Sweep', 1.2), ('Part.L', .75)]:
            x, y, z = sample(name, 10)
            angles[name] = (-strength*(2*abs(z)+abs(x)), strength*(-4*z+2*y), strength*2*z)
        tilt = 9*tanh(roll/9)
        back = max(0, -pitch)
        for side, sign in (('.L', 1), ('.R', -1)):
            for part in ('Temple', 'TempleTip'):
                name = part+side
                x, y, z = sample(name, 13)
                angles[name] = (sign*4.5*z+1.4*x, -sign*(abs(z)+abs(y)), 3*z)
            for part in ('Nape', 'NapeTip'):
                name = part+side
                x, y, z = sample(name)
                angles[name] = (4*sign*z+1.6*x+.34*back+1.6*abs(z)+3*max(0, -tanh(yaw/25)),
                                -.32*tilt+3*z+y-sign*2*abs(z), 4*z)
        for name in ('Back', 'BackTip'):
            x, y, z = sample(name, 18)
            angles[name] = (.86*back+3*abs(z)+1.8*abs(x)+2*abs(tanh(yaw/26)),
                            -.35*tilt+5*z+2*y, 5*z)
        # При повороте к длинной пряди она огибает плечо спереди.
        # Обратный ход в сторону груди короче свободного хода наружу.
        turn = max(0, -yaw)
        lift = min(25, .43*turn)+.78*max(0, pitch)
        x, y, z = sample('Fall.R', 21)
        angles['Fall.R'] = (-lift-3*z+2*x-2.5*abs(z)-2.8*abs(x),
                            -.65*tilt-3*z+1.7*y, 5*z)
        for name, gain in [('Inner.R', .75), ('Tip.R', 1.), ('Middle.R', .87), ('End.R', 1.1)]:
            x, y, z = sample(name, 25)
            angles[name] = (gain*(-5*z+2*x-1.5*abs(x)-3*abs(z)), gain*(-10*z+4*y), gain*8*z)
        yield angles


def bake(rig, action, enabled=True):
    """Заменить вращения Hair.*. Без инерции сохраняется обход плеч и ворота."""
    if len(action.slots) != 1 or len(action.layers) != 1 or len(action.layers[0].strips) != 1:
        raise ValueError('Нужен Action с одним слоем, слотом и полосой')
    render = bpy.context.scene.render
    fps = render.fps / render.fps_base
    start, end = map(round, action.frame_range)
    frames = range(start, end+1)
    curves = action.layers[0].strips[0].channelbags[0].fcurves
    motion = list(_motion(rig, curves, frames))
    samples = list(_angles(motion, fps, enabled))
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
