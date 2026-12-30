"""Мимика Naomi Body 02. Локальные размеры и контрольные точки заданы в мм."""

from math import cos, pi, sin
import re

import bpy
from mathutils.bvhtree import BVHTree


# Драйверы используют только простые выражения Blender. Значения костей и
# весов вычисляются и при запуске с --disable-autoexec.
_PARAMS = {
    'ne': 'Face.Neutral', 'sm': 'Face.SoftSmile', 'bl': 'Face.Blink', 'ct': 'Face.Content',
    'su': 'Face.Surprised', 'wi': 'Face.Wink', 'wl': 'Face.Wink.L',
    'gx': 'Gaze.X', 'gz': 'Gaze.Z', 'jaw': 'Jaw.Open',
    **{k + side: control + '.' + side for side in 'LR' for k, control in
       [('lid', 'Lid.Close'), ('wide', 'Lid.Wide'), ('br', 'Brow.Lift'), ('tilt', 'Brow.Tilt')]},
    **{'v' + v: 'Viseme.' + v for v in 'AIEUOMF'},
}
CONTROLS = tuple(_PARAMS.values())
SIGNED = ('Gaze.', 'Brow.')
POSES = {1: {}, 10: {'ne': 1}, 31: {'sm': 1}, 61: {'bl': 1}, 91: {'ct': 1},
         121: {'su': 1}, 151: {'wi': 1}, 181: {}}
SKIN = 'Skin.CrownToFeet'


def face_pose(rig, frame):
    """Поставить контрольный кадр или плавно перейти между соседними."""
    frame = max(1, min(181, frame))
    a, b = next((a,b) for a,b in zip(POSES, list(POSES)[1:]) if a <= frame <= b)
    t = (frame - a) / (b - a)
    t = t*t*(3 - 2*t)
    for name, prop in _PARAMS.items():
        rig[prop] = (1 - t)*POSES[a].get(name, 0.) + t*POSES[b].get(name, 0.)
    rig.update_tag()


def weights(rig):
    """Снимок для экспортёра сразу после face_pose, в порядке KeyBlock."""
    bpy.context.view_layer.update()
    return {o.name: {k.name: k.value for k in o.data.shape_keys.key_blocks[1:]}
            for o in bpy.context.scene.objects if o.type == 'MESH' and o.data.shape_keys
            and o.name.startswith(('Eye.', 'Accent.', SKIN))}


def _drive(rig, owner, attr, expr, index=-1):
    d = owner.driver_add(attr, index).driver
    d.type = 'SCRIPTED'
    for name in sorted(set(re.findall(r'\b[a-zA-Z]+\b', expr)).intersection(_PARAMS)):
        v = d.variables.new()
        v.name = name
        v.type = 'SINGLE_PROP'
        v.targets[0].id = rig
        v.targets[0].data_path = '["' + _PARAMS[name] + '"]'
    d.expression = expr
    assert d.is_simple_expression and expr == d.expression, expr


def _key(rig, ob, name, expr, points):
    if not ob.data.shape_keys:
        ob.shape_key_add(name='Basis', from_mix=False)
    key = ob.shape_key_add(name=name, from_mix=False)
    key.data.foreach_set('co', [c * .001 for p in points for c in p])
    _drive(rig, key, 'value', expr)


def _depth(bvh, x, z):
    p, _, _, _ = bvh.ray_cast((x, -200, z), (0, 1, 0))
    if p is None:
        raise ValueError((x, z))
    return p.y


def _points(ob):
    return [tuple(c * 1000 for c in v.co) for v in ob.data.vertices]


def _surface(ob, points):
    faces = [p.vertices[:] for p in ob.data.polygons
             if ob.name != SKIN or points[p.vertices[0]][2] > -140]
    return BVHTree.FromPolygons(points, faces)


def _eye(rig, skin, side):
    # Сохраняются смещения обоих глаз относительно центра исходной головы.
    sign, off, level = (1, 0, 0) if side == 'L' else (-1, 1.292, -1.875)
    def eye(name):
        return bpy.data.objects['Eye.' + name + '.' + side]
    happy = 'min(1,ct+' + ('wl' if side == 'L' else 'wi') + ')'
    blink = f'min(1-{happy},bl+lid{side})'
    opened = f'max(0,1-{happy}-{blink})'
    wide = f'min(1,su+wide{side})*{opened}'
    narrow = f'min(1,sm+wi+wl)*max(0,{opened}-{wide})'
    ob = eye('Brow')
    points = _points(ob)
    for key, expr, tilt in (
            ('BrowUp', f'min(1,max(0,br{side}+.86*su+.19*ct+.08*sm))', 0),
            ('BrowDown', f'max(0,-br{side})', 0),
            ('BrowInnerUp', f'max(0,tilt{side})', 1),
            ('BrowInnerDown', f'max(0,-tilt{side})', 1)):
        result = []
        for x, y, z in points:
            t = (abs(x) - off - 16.25) / 50.67
            dz = (4.3 - 6.6*t if tilt else 6.2 + 1.3*sin(pi*t))
            h = z + dz * (-1 if 'Down' in key else 1)
            result.append((x, _depth(skin, x, h) - .58, h))
        _key(rig, ob, key + '.' + side, expr, result)

    for part in ('LowerLid', 'UpperLid', 'Sclera', 'Iris', 'Pupil', 'Glint',
                 'Crease', 'Liner', 'Wing', 'Lash1', 'Lash2', 'Lash3',
                 'Kohl1', 'Kohl2', 'Kohl3'):
        ob = eye(part)
        points = _points(ob)
        layers = ('Sclera', 'Iris', 'Pupil', 'Glint')
        offsets = {'Sclera': .82, 'Iris': 1.05, 'Pupil': 1.31, 'Glint': 1.62}
        # У каждой ленты постоянная ширина ряда. Средина ряда нужна,
        # чтобы сохранить исходную толщину и заострение кончика.
        rows = {}
        for x, _, z in points:
            rows.setdefault(x, []).append(z)
        center = {x: (max(zs) + min(zs)) * .5 for x, zs in rows.items()}
        for key, expr in (('Blink', blink), ('Content', happy),
                          ('EyeWide', wide), ('CheekLift', narrow)):
            result = []
            for x, y, z in points:
                u = abs(x) - off
                t = (u - 20.42) / 41.25
                arc = 4*t*(1-t)
                edge = z - center[x]
                if key in ('Blink', 'Content'):
                    line = level + (-3.7 + 1.3*t - 4.6*arc if key == 'Blink'
                                    else -4.8 + 1.5*t + 5.75*arc)
                    if part in layers:
                        h = line + .013*(z - level)
                        depth = offsets[part] * .6
                    elif part == 'Liner':
                        h, depth = line + 1.10*edge, 2.15
                    elif part == 'UpperLid':
                        h, depth = line + 2.45 + edge, 1.1
                    elif part == 'Crease':
                        h, depth = line + 6.15 + edge, .68
                    elif part == 'Wing':
                        h, depth = line - .7 + .74*edge, 1.9
                    elif part.startswith('Lash'):
                        s = (u - (19.42, 45, 55)[int(part[-1])-1]) / (13.08, 6.25, 7.5)[int(part[-1])-1]
                        h = line + edge + (1.3 if part == 'Lash1' else 1 + 4.9*s*s)
                        depth = 2.18
                    else:
                        h, depth = line + .4*edge, .49
                else:
                    # При расширении раскрываем верхнее веко сильнее нижнего.
                    # Для улыбки работает только нижняя часть глазной щели.
                    if part in layers:
                        r = max(-1, min(1, (z-level-1.3) / 9.2))
                        dz = (1.25 + 3.05*r if key == 'EyeWide' else 1.85*(1-r))
                        # Раскрытие века не растягивает сам зрачок.
                        if key == 'EyeWide':
                            if part == 'Pupil':
                                dz = .45 - .14*(z-level-2.63)
                            elif part == 'Glint':
                                dz = .95
                            elif part == 'Iris':
                                dz = 1.1 + 2.05*r
                        depth = offsets[part]
                    elif part == 'LowerLid' or part.startswith('Kohl'):
                        dz, depth = (-1.8 if key == 'EyeWide' else 3.7), 1.1
                    else:
                        dz = 4.3 if key == 'EyeWide' else -.15
                        depth = .7 if part == 'Crease' else 1.45 if part == 'UpperLid' else 2.1
                    h = z + dz * max(0, arc)
                result.append((x, _depth(skin, x, h) - depth, h))
            _key(rig, ob, key + '.' + side, expr, result)

        if part == 'Pupil':
            # В середине моргания убираем часть вертикального сжатия.
            # В обеих крайних точках поправка строго нулевая.
            _key(rig,ob,'PupilArc',f'4*({opened})*(1-({opened}))',
                 ((x, y-.06, z+.16*(z-level-2.63)) for x,y,z in points))
        if part not in ('Iris', 'Pupil', 'Glint'):
            continue
        sclera = eye('Sclera')
        surface = _surface(sclera, _points(sclera))
        for key, direction, dx, dz in (('Left', 'gx', 4.5, 0), ('Right', '-gx', -4.5, 0),
                                      ('Up', 'gz', 0, 2.2), ('Down', '-gz', 0, -2.2)):
            result = []
            for x, y, z in points:
                a = x + dx
                h = z + dz
                # Внешняя кромка радужки подстраивается под границу склеры.
                p = surface.ray_cast((a, -200, h), (0, 1, 0))[0]
                if p is None:
                    for _ in range(13):
                        h = h * .9 + (level + 1.5)*.1
                        p = surface.ray_cast((a, -200, h), (0, 1, 0))[0]
                        if p is not None:
                            break
                depth = {'Iris': 1.28, 'Pupil': 1.78, 'Glint': 2.19}[part]
                result.append((a, p.y - depth, h))
            _key(rig, ob, 'Look' + key, f'max(0,{direction})*{opened}/max(1,abs(gx)+abs(gz))', result)


def _mouth_sheet(skin):
    # Стилизованный просвет и язык. Узкая нейтральная лента утоплена под
    # исходную линию губ. Ряды по краям образуют тёмный контур отверстия.
    verts, faces, colors, uv = [], [], [], []
    bands = ((-1, (.044,.009,.012)), (-.87, (.078,.015,.022)),
             (-.82, (.45,.096,.077)), (-.55, (.62,.145,.117)),
             (-.28, (.66,.175,.141)), (-.23, (.31,.049,.047)),
             (.48, (.22,.034,.032)), (.81, (.14,.02,.025)),
             (.85, (.053,.01,.012)), (1, (.042,.009,.012)))
    for i in range(65):
        u = -cos(pi*i/64)
        x = u*17
        for j, (v, color) in enumerate(bands):
            z = -61.32 + 4.2*u*u + .38*u + .018*v
            verts.append((x*.001, (_depth(skin,x,z)+.13)*.001, z*.001))
            colors.append((*color,1))
            uv.append(((u+1)*.5,(v+1)*.5))
            n = len(verts)-1
            if i and j:
                faces.append((n-11,n-1,n,n-10))
    mesh = bpy.data.meshes.new('Accent.Mouth')
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    attr = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
    attr.data.foreach_set('color', [c for rgba in colors for c in rgba])
    mesh.color_attributes.active_color = attr
    layer = mesh.uv_layers.new()
    layer.uv.foreach_set('vector', [v for l in mesh.loops for v in uv[l.vertex_index]])
    mesh.materials.append(bpy.data.objects['Accent.Smile'].data.materials[0])
    ob = bpy.data.objects.new('Accent.Mouth',mesh)
    ob['kind'] = 'Ink'
    bpy.data.collections['02 Features'].objects.link(ob)
    return ob, uv


# Полуширина, высота просвета, подъём уголков, подъём верхней губы,
# показатель кривизны контура. Виземы — интерпретация для речи.
_MOUTHS = {
    'Neutral': (11.0,0,-.65,0,1),
    'SoftSmile': (19.1,0,5.45,.55,1),
    'JawOpen': (13.6,18,1,3.25,.75),
    'Viseme.A': (14.4,15,.8,3.1,.61),
    'Viseme.I': (17.8,3.9,2.7,1.7,.84),
    'Viseme.E': (16.4,8,2.25,2.8,.82),
    'Viseme.U': (5.65,6.8,0,1.6,.53),
    'Viseme.O': (7,12.9,0,3.4,.53),
    'Viseme.M': (9.5,0,-.1,.7,1),
    'Viseme.F': (12.2,2.5,-1,1.15,.77),
}


def _mouth(rig, skin_ob, skin, body):
    # Одна форма на общей сетке тела. Остальные ключи хранятся на лентах.
    jaw = list(body)
    for i, (x, y, z) in enumerate(body):
        if -145 < z < -57 and y < -6:
            q = min(1, (-z-57)/26, (145+z)/42) * min(1, (-y-6)/48)
            q = q*q*(3-2*q)
            jaw[i] = x, y + q*2.9, z - q*6.2

    sheet, uv = _mouth_sheet(skin)
    obs = [bpy.data.objects['Accent.' + o] for o in ('Smile','Vermilion','LipLight')] + [sheet]
    denominator = 'max(1,ne+bl+sm+ct+wi+wl+jaw+su+vA+vI+vE+vU+vO+vM+vF)'
    signals = {'Neutral': '(ne+bl)', 'SoftSmile': '(sm+ct+wi+wl)', 'JawOpen': 'jaw',
               **{'Viseme.' + k: 'v' + k for k in 'AIEUOMF'}}
    signals['Viseme.O'] = '(su+vO)'
    opened = '(jaw+.833*vA+.217*vI+.444*vE+.378*vU+.717*(su+vO)+.139*vF)/' + denominator
    _key(rig, skin_ob, 'JawOpen', opened, jaw)
    for key, (radius,gap,lift,up,power) in _MOUTHS.items():
        surf = skin if not gap else _surface(skin_ob, [
            (x, y+(y1-y)*gap/18, z+(z1-z)*gap/18)
            for (x,y,z),(_,y1,z1) in zip(body,jaw)])
        for ob in obs:
            points = _points(ob)
            result = []
            for i,(x,y,z) in enumerate(points):
                if ob == sheet:
                    u,v = (a*2-1 for a in uv[i])
                elif ob.name == 'Accent.LipLight':
                    u, v = x/17, -1.
                else:
                    u, v = (i//5 - 28)/28, 1 if ob.name == 'Accent.Smile' else -1
                    if ob.name == 'Accent.Vermilion':
                        u *= .86 if gap else .67
                fac = max(.0001,1-u*u)**power
                mid = -61.32 + up + lift*u*u - gap*.5
                if ob == sheet:
                    v += .29*(1-v*v)*(1-u*u)
                    h = mid + v*max(.018, gap*.5*fac)
                    depth = 1.13 if gap else -.13
                else:
                    edge = z - points[i//5*5+2][2]
                    if ob.name == 'Accent.LipLight':
                        edge = edge - (2.4 if gap else 3.3)
                    elif ob.name == 'Accent.Vermilion':
                        edge = edge*.65 - (.35 if gap else 1.0)
                    h = mid + v*gap*.5*fac + edge
                    depth = 1.19 if ob.name == 'Accent.Smile' else .61
                a = u*radius
                result.append((a, _depth(surf,a,h)-depth, h))
            _key(rig, ob, key, signals[key] + '/' + denominator, result)
    # Компенсация выпуклости нижней губы на промежуточных фазах.
    expr = f'min(1,5*({opened})*(1-{opened}))'
    for ob in (sheet, obs[1], obs[2]):
        _key(rig, ob, 'LipRoll', expr,
             ((x, y - (1.29 if ob == sheet else 1.55), z) for x,y,z in _points(ob)))
    return opened


def _bones(rig, opened):
    if rig.type != 'ARMATURE':
        return
    # Кости задают ориентацию будущих вложений. Голова и глаза уже
    # деформируются ключами, поэтому эти три кости не дублируют веса.
    for name in ('Jaw','Eye.L','Eye.R'):
        bone = rig.pose.bones[name]
        bone.rotation_mode = 'QUATERNION'
        if name == 'Jaw':
            paths = [f'cos(.051*{opened})', f'sin(.051*{opened})']
        else:
            paths = ['cos(.094*gx)*cos(.054*gz)', '-cos(.094*gx)*sin(.054*gz)',
                     'sin(.094*gx)*sin(.054*gz)', '-sin(.094*gx)*cos(.054*gz)']
        for i, expr in enumerate(paths):
            _drive(rig, bone, 'rotation_quaternion', expr, i)


def build(rig):
    for p in CONTROLS:
        rig[p] = 0.
        rig.id_properties_ui(p).update(default=0., min=-1. if p.startswith(SIGNED) else 0.,
                                       max=1., precision=3)
    head = bpy.data.objects[SKIN]
    points = _points(head)
    skin = _surface(head, points)
    for side in 'LR':
        _eye(rig, skin, side)
    _bones(rig, _mouth(rig, head, skin, points))
    face_pose(rig, 1)
    bpy.context.view_layer.update()
