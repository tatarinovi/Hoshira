"""Юбка Eclipse. Общая поверхность складок и запекание движения в Action рига."""
from math import pi
from mathutils import Quaternion, Vector

import bpy
import numpy as np


CHANNELS = ('Skirt.Swing', 'Skirt.Twist', 'Skirt.Lift.L', 'Skirt.Lift.R',
            'Skirt.Open', 'Skirt.Fold')


def _ease(value):
    t = np.clip(value, 0., 1.)
    return t*t*(3.-2.*t)


def _cloth(points):
    """Одна система координат для подкладки, клиньев, обтачки и вышивки. Метры."""
    x, y, z = points.T
    h = -z
    t = _ease((h-.475)/.246)
    free = t*t
    angle = np.arctan2(.77*x, .006+.025*_ease((h-.485)/.135)-y)
    s, c = np.sin(angle), np.cos(angle)
    # Неравномерные продольные складки расходятся веером от пояса.
    phase = 9*angle + .83*np.sin(3*angle+.7) + .63*t*np.cos(4*angle)
    pleat = np.sin(phase) - .32*np.cos(2*phase+.7) + .35*np.sin(6*angle-1.1*t)
    radial = .002 + t*(.004 + .008*pleat)
    drop = free*(.0034*np.cos(6*angle-.7) + .0025*np.sin(phase))
    basis = points + np.column_stack((radial*s, -radial*c, drop))

    def mode(out, up, slide=0):
        return np.column_stack((s*out + c*slide, -c*out + s*slide, up))

    left = .5+.5*np.tanh(x/.068)
    # Направление шага подхватывает перед, бок и заднюю кромку по-разному.
    lift = mode(free*(.008+.007*c), free*(.003+.013*c))
    # Диагональная сборка при сгибании бедра не доходит до пояса и канта.
    u = (h-.58+.021*np.cos(3*angle))/.042
    tuck = .003*np.sin(4*u)*np.exp(-u*u)*(.33+.67*c*c)
    # При посадке ткань ложится на бёдра, а не встаёт торчком. Возвращаем
    # смещение переда в пространство выкройки через обратный угол сгиба.
    front = _ease((c-.14)/.72)
    along = np.clip((h-.573)/.162, 0., 1.)
    forward = -.052*_ease(along)*front
    sag = (.019*np.exp(-((h-.661)/.052)**2) - .028*along**3
           + .011*_ease((h-.608)/.077)*_ease(np.abs(x)/.07))*front
    pitch = .227+1.274*_ease((h-.516)/.286)
    # Прижимаем к бедру край, разглаживаем сгибы там, где ткань натянута.
    sag -= front * _ease((h-.62)/.105) * (.011 + .007*np.exp(-(x/.05)**2))
    seat = mode(tuck-.006*t*pleat*front, -.65*drop*front)
    seat[:, 1] += forward*np.cos(pitch) - sag*np.sin(pitch)
    seat[:, 2] += forward*np.sin(pitch) + sag*np.cos(pitch)
    # Плавное ограничение подкладки и подола плоскостью сиденья.
    # Расчётная плоскость опоры проходит на 143 мм ниже центра таза.
    opening = mode(.017*free, .004*free)
    raised = basis + seat + .24*(opening+lift)
    depth = (raised[:, 1]-.026)*np.sin(pitch) - (raised[:, 2]+.602)*np.cos(pitch)
    support = .89*.009*np.logaddexp(0., (depth-.143)/.009)
    seat[:, 1] -= support*np.sin(pitch)
    seat[:, 2] += support*np.cos(pitch)
    deltas = (
        np.column_stack((free*.021, free*.005*np.sin(3*angle), -.006*free*s)),
        mode(free*.003*np.sin(phase), .004*free*np.cos(3*angle), .034*free),
        lift*left[:, None], lift*(1-left[:, None]),
        opening,
        seat
    )
    # Блики по гребню и полутень в глубине складок сохраняют исходный тон.
    light = 1. + (.045 + .095*t)*np.tanh(1.25*pleat) - .055*t*np.cos(phase)
    return basis, deltas, light


def _bind(obj, points):
    """Плавный переход через середину полотна, не более четырёх влияний."""
    x, _, z = points.T
    t = _ease((-z-.516)/.286)
    # Поле дальнего бедра затухает к боковому шву. В центре угловой вклад
    # промежуточной кости переносится на бедро и таз без скачка на оси X.
    near = _ease(np.abs(x)/.074)
    share = _ease(.5+x/.21)
    bend = 2*t*(1-t)*near
    leg = t-.5*bend
    fields = {'Hips': 1-leg-bend,
              'UpperLeg.L': leg*share, 'UpperLeg.R': leg*(1-share),
              'Bend.UpperLeg.L': bend*(x > 0), 'Bend.UpperLeg.R': bend*(x < 0)}
    for name, weights in fields.items():
        group = obj.vertex_groups.get(name)
        if group:
            obj.vertex_groups.remove(group)
        if weights.max() > 0:
            group = obj.vertex_groups.new(name=name)
            for i in np.flatnonzero(weights > 0):
                group.add([int(i)], float(weights[i]), 'REPLACE')


def build(rig):
    """Однократная доработка привязанного комплекта RC4 без изменения топологии."""
    parts = [o for o in bpy.data.collections['10 Eclipse'].objects
             if o.name.startswith('Eclipse.Skirt.')]
    if len(parts) != 10 or any(o.parent != rig or o.data.shape_keys for o in parts):
        raise ValueError('Ожидались десять исходных деталей юбки Eclipse')
    for name in CHANNELS:
        rig[name] = 0.
        rig.id_properties_ui(name).update(min=-1., max=1., default=0.)
    rig.update_tag()
    bpy.context.view_layer.update()
    for obj in parts:
        verts = obj.data.vertices
        points = np.empty((len(verts), 3), dtype='f')
        verts.foreach_get('co', points.ravel())
        basis, deltas, light = _cloth(points)
        if '.Panel.' in obj.name:
            # Последние ряды выкройки отведены под лиловый кант и чёрную кромку.
            pigment = obj.data.color_attributes['Pigment'].data
            rgba = np.empty((len(verts), 4), dtype='f')
            pigment.foreach_get('color', rgba.ravel())
            light.reshape(30, -1)[24:] = 1.
            rgba[:, :3] *= light[:, None]
            pigment.foreach_set('color', rgba.ravel())
        verts.foreach_set('co', basis.astype('f').ravel())
        obj.data.update()
        _bind(obj, points)
        obj.shape_key_add(name='Basis', from_mix=False)
        for name, delta in zip(CHANNELS, deltas):
            key = obj.shape_key_add(name=name, from_mix=False)
            key.data.foreach_set('co', (basis+delta).astype('f').ravel())
            key.slider_min = -1.
            driver = key.driver_add('value').driver
            driver.type = 'AVERAGE'
            var = driver.variables.new()
            var.type = 'SINGLE_PROP'
            var.targets[0].id = rig
            var.targets[0].data_path = f'["{name}"]'
    bpy.context.view_layer.update()


def _fk(rig, curves, frames):
    """В FK достаточно локальных кривых. Не вычисляем заново меши всей сцены."""
    table = {(c.data_path, c.array_index): c for c in curves if not c.mute}
    names = ('Root', 'Hips', 'Spine', 'UpperLeg.L', 'UpperLeg.R')
    bones = rig.data.bones
    basis = {n: bones[n].matrix_local.to_quaternion() for n in names}
    channels = {}
    for n in names:
        for prop, count in (('rotation_quaternion', 4), ('location', 3)):
            path = rig.pose.bones[n].path_from_id(prop)
            channels[n, prop] = [table.get((path, i)) for i in range(count)]
    previous = None
    for f in frames:
        def rot(n):
            q = Quaternion([c.evaluate(f) if c else float(i == 0)
                            for i, c in enumerate(channels[n, 'rotation_quaternion'])])
            return basis[n] @ q.normalized() @ basis[n].inverted()

        def shift(n):
            return basis[n] @ Vector([c.evaluate(f) if c else 0. for c in channels[n, 'location']])

        root = rot('Root')
        hip = bones['Hips'].head_local - bones['Root'].head_local + shift('Hips')
        position = bones['Root'].head_local + shift('Root') + root @ hip
        pelvis = root @ rot('Hips')
        previous = pelvis.to_euler('XYZ', previous) if previous else pelvis.to_euler()
        left, right = rot('UpperLeg.L').to_euler(), rot('UpperLeg.R').to_euler()
        yield (*position, previous.z+.94*rot('Spine').to_euler().z,
               -left.x, -right.x, left.y, right.y)


def _motion(rig, frames):
    pose = rig.pose.bones
    bones = rig.data.bones
    previous = None
    for f in frames:
        bpy.context.scene.frame_set(f)
        pelvis = pose['Hips'].matrix @ bones['Hips'].matrix_local.inverted()
        inv = pelvis.inverted()

        def relative(name):
            return (inv @ pose[name].matrix @ bones[name].matrix_local.inverted()).to_euler()

        previous = pelvis.to_euler('XYZ', previous) if previous else pelvis.to_euler()
        l, r = relative('UpperLeg.L'), relative('UpperLeg.R')
        yield (*pose['Hips'].head, previous.z+.94*relative('Spine').z, -l.x, -r.x, l.y, r.y)


def _lag(target, fps, hz):
    """Отклик затухающей пружины, четыре шага интегрирования на кадр."""
    state = target[0].copy()
    speed = np.zeros_like(state)
    step = 2*pi*hz/(4*fps)
    result = []
    for sample in target:
        for _ in range(4):
            speed += step*(sample-state-1.24*speed)
            state += step*speed
        result.append(state-sample)
    return np.array(result)


def _response(samples, fps, enabled):
    x, y, z, turn, l, r, roll_l, roll_r = samples.T
    # Геометрический запас сохраняется при выключенной инерции.
    split = np.abs(l-r)
    sit = _ease((.5*(l+r)-.15)/1.12)
    spread = np.abs(roll_l-roll_r)
    opening = np.clip(.68*split+.35*spread+.24*sit, 0., 1.)
    lift_l = .46*np.tanh(1.7*(l-r)) + .24*sit
    lift_r = .46*np.tanh(1.7*(r-l)) + .24*sit
    swing = twist = np.zeros_like(l)
    if enabled:
        dx, dy, dz, yaw, dl, dr, _, _ = _lag(samples, fps, 1.55).T
        flutter = _lag(l-r, fps, 2.25)
        swing = .81*np.tanh(26*dx + 1.9*(dl-dr))
        twist = .9*np.tanh(6.7*yaw + 2.05*flutter)
        lift_l += .77*np.tanh(4.5*dl + 10*dz - 9*dy)
        lift_r += .77*np.tanh(4.5*dr + 10*dz - 9*dy)
        opening += .13*np.tanh(12*dz-6*dy)
    values = np.column_stack((swing, twist, lift_l, lift_r, opening, sit))
    ids = np.arange(len(values))
    fade = _ease(np.minimum(ids, ids[::-1])/(.2*fps))
    return np.clip(values, -1., 1.) * fade[:, None]


def bake(rig, action, enabled=True):
    """Заменить только шесть каналов подола в замкнутом Action с покоем на краях."""
    if len(action.slots) != 1 or len(action.layers) != 1 or len(action.layers[0].strips) != 1:
        raise ValueError('Нужен Action с одним слоем, слотом и полосой')
    scene = bpy.context.scene
    fps = scene.render.fps/scene.render.fps_base
    start, end = map(round, action.frame_range)
    frames = range(start, end+1)
    anim = rig.animation_data_create()
    curves = action.layers[0].strips[0].channelbags[0].fcurves
    ik = any('CTRL.AnkleFoot.' in c.data_path for c in curves)
    old, current = anim.action, scene.frame_current
    try:
        anim.action = action
        samples = np.array(list(_motion(rig, frames) if ik else _fk(rig, curves, frames)))
        values = _response(samples, fps, enabled)
        values[np.abs(values) < 1e-4] = 0.
        for name, column in zip(CHANNELS, values.T):
            curve = action.fcurve_ensure_for_datablock(rig, f'["{name}"]', group_name='Skirt')
            keys = curve.keyframe_points
            keys.clear()
            keys.add(len(frames))
            keys.foreach_set('co', np.column_stack((frames, column)).astype('f').ravel())
            for key in keys:
                key.interpolation = 'LINEAR'
            curve.update()
    finally:
        if ik:
            scene.frame_set(start)
        anim.action = old
        if ik:
            scene.frame_set(current)
